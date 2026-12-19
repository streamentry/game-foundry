extends RefCounted
## Vendored from shared/foundry-telemetry, foundry-telemetry v2 (2026-12-19). Edit there, then run tools/sync_foundry_telemetry.py.
## Usage telemetry core for the factory service. No nodes, no network, no engine singletons
## beyond Time/Crypto defaults, so every rule is testable headless with injected hooks.
##
## Contract (telemetry repo sdk/NATIVE.md):
##  - Consent policy "default_on" (the default, owner decision 2026-12-19): a configured build starts
##    enabled on first launch; set_consent(false) from the Settings switch turns it off and the choice
##    is kept across launches. Policy "opt_in": off until set_consent(true).
##  - Missing or invalid config makes every method a silent no-op that stores nothing.
##  - Random install, session and event UUIDs. No hardware, advertising, IP or user-agent data.
##  - Allowlisted event names and property keys, bounded values, no user content.
##  - Bounded queue (500 events, 256 KiB), events older than 7 days pruned, stable event ids on retry.
##  - Game logic never waits: callers ask prepare_batch(), seal it on a worker thread and send it.
##  - set_consent(false) clears the queue and the install id, records the opt-out and ignores
##    in-flight responses.

const Wire := preload("telemetry_wire.gd")

const DAY_MS := 86400000
const MAX_EVENTS := 500
const MAX_QUEUE_BYTES := 262144
const MAX_AGE_MS := 7 * DAY_MS
const MAX_BATCH := 25
const SDK_VERSION := "godot-1.0.0"
const SEND_DELAY_MS := 3000
const SEND_JITTER_MS := 2000
const MAX_PROPS := 8
const SCHEMA := 1

const PLATFORMS := ["ios", "android", "macos", "windows", "linux", "web", "other"]
const ENVIRONMENTS := ["production", "development", "staging"]
const POLICIES := ["default_on", "opt_in"]
const DEFAULT_POLICY := "default_on"

## Property keys a game may send. Money and transaction keys of the service allowlist are left out
## on purpose: these games have no purchases or ads, and a monetisation field is a policy decision.
const ALLOWED_PROPS := ["feature", "level", "duration_seconds", "duration_ms", "error_code", "source",
	"achievement", "result", "reason", "step", "dropped_count"]
const _NUMERIC_PROPS := ["level", "duration_seconds", "duration_ms", "step", "dropped_count"]

## Coarse game events a game may track. Lifecycle events are emitted by this class only.
const DEFAULT_EVENTS := ["level_start", "level_complete", "puzzle_start", "puzzle_complete", "hint_used",
	"feature_used", "achievement_unlocked", "daily_complete", "tutorial_complete"]

const _CODE_RE := "^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$"
const _APP_RE := "^[a-z0-9][a-z0-9._-]{0,127}$"
const _LOCALE_RE := "^[a-zA-Z0-9-]{1,24}$"

var _cfg: Dictionary = {}
var _configured := false
var _store: Object = null
var _now: Callable
var _uuid: Callable
var _rand: Callable
var _nonce: Callable
var _allowed: Dictionary = {}

var _state: Dictionary = {}
var _session := ""
var _active := false
var _active_day := ""
var _started_ms := 0
var _in_flight := false
var _retry_at := 0
var _failures := 0
var _losses := 0
var _due_at := 0
var _generation := 0
var _code_re := RegEx.new()
var _rng := RandomNumberGenerator.new()


## cfg: endpoint, key, kid, app, environment, platform, version, os, device, locale, policy (strings).
## store: any object with load_state() -> Dictionary and save_state(Dictionary).
## hooks (all optional): now_ms, uuid, rand (0..1), nonce (12 bytes) as Callables.
func _init(cfg: Dictionary, store: Object, hooks: Dictionary = {}) -> void:
	_cfg = cfg.duplicate()
	_store = store
	_rng.randomize()
	_code_re.compile(_CODE_RE)
	_now = hooks.get("now_ms", Callable(self, "_default_now"))
	_uuid = hooks.get("uuid", Callable(self, "_default_uuid"))
	_rand = hooks.get("rand", Callable(self, "_default_rand"))
	_nonce = hooks.get("nonce", Callable(self, "_default_nonce"))
	for n in DEFAULT_EVENTS:
		_allowed[n] = true
	_configured = _config_ok()
	if _configured and not _load() and _cfg["policy"] == "default_on":
		_turn_on() # first launch (or unreadable file) under the default-on policy


# ---- public API ------------------------------------------------------------------------------

## True when build-time configuration is present and valid. False means everything is a no-op.
func available() -> bool:
	return _configured


func consent() -> bool:
	return _configured and bool(_state.get("consent", false))


## True when the player turned telemetry off. The choice is stored and outlives restarts.
func opted_out() -> bool:
	return _configured and bool(_state.get("opted_out", false))


## Adds game-specific event names to the allowlist (must match [A-Za-z0-9][A-Za-z0-9_.-]{0,63}).
func allow_events(names: Array) -> void:
	for n in names:
		if _name_ok(str(n)):
			_allowed[str(n)] = true


func set_consent(on: bool) -> void:
	if not _configured:
		return
	if on:
		if consent():
			return
		_turn_on()
	else:
		_generation += 1
		_state = _fresh_state()
		_state["opted_out"] = true # remember the choice; no id and no events stay on disk
		_session = ""
		_active = false
		_active_day = ""
		_in_flight = false
		_retry_at = 0
		_failures = 0
		_losses = 0
		_due_at = 0
		_save()


func foreground() -> void:
	if not consent() or _active:
		return
	_active = true
	_started_ms = int(_now.call())
	_session = str(_uuid.call())
	_active_day = _utc_day(_started_ms)
	_enqueue("session_start", {})


## Call about once a minute while the app is open. Emits active_day when the UTC day rolls over.
func heartbeat() -> void:
	if not consent() or not _active:
		return
	var today := _utc_day(int(_now.call()))
	if today != _active_day:
		_active_day = today
		_enqueue("active_day", {})


func background() -> void:
	if not consent() or not _active:
		return
	var now := int(_now.call())
	_active = false
	_enqueue("session_end", {"duration_seconds": maxi(0, int(round((now - _started_ms) / 1000.0)))})
	_session = ""
	_due_at = now


## Records an allowlisted game event. Returns true when it was queued.
func track(event_name: String, props: Dictionary = {}) -> bool:
	if not consent() or not _name_ok(event_name) or not _allowed.has(event_name):
		return false
	return _enqueue(event_name, _clean_props(props))


## Bumps every time consent is withdrawn, so late HTTP outcomes can be told apart and ignored.
func generation() -> int:
	return _generation


func pending() -> int:
	return (_state.get("queue", []) as Array).size()


## Shown only through an explicit privacy action; never log or send it to support.
func install_id_for_privacy() -> String:
	return str(_state.get("install_id", "")) if consent() else ""


## Milliseconds until the next send attempt, or -1 when there is nothing to schedule.
func next_delay_ms() -> int:
	if not consent() or _in_flight or pending() == 0:
		return -1
	return maxi(0, maxi(_due_at, _retry_at) - int(_now.call()))


## Step one of sending (main thread, cheap). Returns {} when nothing may be sent right now, else
## {"ids": Array, "clear": PackedByteArray, "generation": int}. Marks a request in flight until
## finish_flight() or abort_flight().
func prepare_batch() -> Dictionary:
	if not consent() or _in_flight:
		return {}
	var now := int(_now.call())
	if now < _retry_at:
		return {}
	_prune(now)
	if pending() == 0:
		_save()
		return {}
	if _losses > 0 and _active:
		var count := _losses
		_losses = 0
		_enqueue("telemetry_queue_loss", {"dropped_count": count})
	var queue: Array = _state["queue"]
	var batch: Array = queue.slice(0, MAX_BATCH)
	var clear := _clear_bytes(batch)
	while batch.size() > 1 and clear.size() > Wire.MAX_CLEAR_BYTES:
		batch.pop_back()
		clear = _clear_bytes(batch)
	if clear.size() > Wire.MAX_CLEAR_BYTES:
		queue.pop_front()
		_losses += 1
		_save()
		return {}
	var ids: Array = []
	for e in batch:
		ids.append(e["id"])
	_in_flight = true
	return {"ids": ids, "clear": clear, "generation": _generation}


## Step two: seal a prepared batch. Pure and thread safe (only reads config), so a worker thread
## may call it. Returns the outer JSON body, or "" when the credentials are invalid.
func seal_batch(batch: Dictionary) -> String:
	return Wire.envelope(batch["clear"], str(_cfg["key"]), str(_cfg["kid"]), _nonce.call())


func endpoint_url() -> String:
	return str(_cfg.get("endpoint", "")).rstrip("/") + "/v1/ingest"


## Convenience for tests and simple callers: prepare and seal in one go. {} when nothing to send.
func build_request() -> Dictionary:
	var batch := prepare_batch()
	if batch.is_empty():
		return {}
	var body := seal_batch(batch)
	if body.is_empty():
		abort_flight(batch)
		return {}
	return {"url": endpoint_url(), "body": body, "batch": batch}


## Step three: apply the HTTP outcome. status 0 means the request never completed.
func finish_flight(batch: Dictionary, status: int, retry_after: String = "", body: String = "") -> void:
	_in_flight = false
	if int(batch.get("generation", -1)) != _generation or not consent():
		return # consent changed while the request was in the air
	var now := int(_now.call())
	var ids: Array = batch["ids"]
	if status == 202:
		var rejected := _rejected_count(body)
		_losses += mini(ids.size(), rejected)
		_drop(ids)
		_failures = 0
		_retry_at = 0
		_due_at = 0 if pending() == 0 else now + 1000
	elif status == 400 or status == 413 or status == 415:
		_losses += ids.size() # permanent batch error: retrying would only repeat it
		_drop(ids)
		_failures = 0
		_retry_at = 0
		_due_at = 0 if pending() == 0 else now + 1000
	elif status == 429:
		_retry_at = now + _retry_after_ms(retry_after, 60)
		_due_at = _retry_at
	else:
		_failures += 1
		var backoff := mini(3600000, 1000 * (1 << mini(_failures, 12)))
		_retry_at = now + maxi(backoff + int(float(_rand.call()) * 1000.0), _retry_after_ms(retry_after, 0))
		_due_at = _retry_at
	_save()


func abort_flight(batch: Dictionary) -> void:
	finish_flight(batch, 0)


# ---- internals -------------------------------------------------------------------------------

func _config_ok() -> bool:
	var endpoint := str(_cfg.get("endpoint", ""))
	if not endpoint.begins_with("https://") or endpoint.length() < 12:
		return false
	if not Wire.valid_credentials(str(_cfg.get("key", "")), str(_cfg.get("kid", "v1"))):
		return false
	if not _full_match(_APP_RE, str(_cfg.get("app", ""))):
		return false
	_cfg["kid"] = str(_cfg.get("kid", "v1"))
	if not ENVIRONMENTS.has(str(_cfg.get("environment", "production"))):
		return false
	_cfg["environment"] = str(_cfg.get("environment", "production"))
	if not PLATFORMS.has(str(_cfg.get("platform", "other"))):
		return false
	_cfg["platform"] = str(_cfg.get("platform", "other"))
	if not POLICIES.has(str(_cfg.get("policy", DEFAULT_POLICY))):
		return false
	_cfg["policy"] = str(_cfg.get("policy", DEFAULT_POLICY))
	return true


func _fresh_state() -> Dictionary:
	return {"schema": SCHEMA, "consent": false, "opted_out": false, "install_id": "", "queue": []}


func _turn_on() -> void:
	_state = _fresh_state()
	_state["consent"] = true
	_state["install_id"] = str(_uuid.call())
	_enqueue("first_open", {})


## Restores the saved state. Returns true when the file records a choice (on with a valid install id,
## or an opt-out); false for a first launch or an unreadable file, where the policy decides.
func _load() -> bool:
	_state = _fresh_state()
	var saved: Variant = _store.load_state() if _store != null else {}
	if not (saved is Dictionary):
		return false
	var s: Dictionary = saved
	if _is_true(s.get("opted_out")):
		_state["opted_out"] = true
		return true
	if not _is_true(s.get("consent")) or not _is_uuid(str(s.get("install_id", ""))):
		return false
	_state["consent"] = true
	_state["install_id"] = str(s["install_id"])
	var now := int(_now.call())
	var queue: Array = []
	var raw: Variant = s.get("queue", [])
	if raw is Array:
		for e in raw:
			if _event_ok(e):
				queue.append({"id": e["id"], "install_id": e["install_id"], "session_id": str(e.get("session_id", "")),
					"name": e["name"], "occurred_at": int(e["occurred_at"]), "props": _clean_props(e.get("props", {}))})
	_state["queue"] = queue
	_prune(now)
	return true


func _event_ok(e: Variant) -> bool:
	if not (e is Dictionary):
		return false
	var d: Dictionary = e
	return d.has("id") and _is_uuid(str(d["id"])) and _is_uuid(str(d.get("install_id", ""))) \
		and d.has("name") and _name_ok(str(d["name"])) and (d.get("occurred_at") is int or d.get("occurred_at") is float)


func _enqueue(event_name: String, props: Dictionary) -> bool:
	var now := int(_now.call())
	var queue: Array = _state["queue"]
	queue.append({"id": str(_uuid.call()), "install_id": _state["install_id"], "session_id": _session,
		"name": event_name, "occurred_at": now, "props": props})
	if _due_at == 0:
		_due_at = now + SEND_DELAY_MS + int(float(_rand.call()) * SEND_JITTER_MS)
	_prune(now)
	_save()
	return true


func _prune(now: int) -> void:
	var queue: Array = _state["queue"]
	var before := queue.size()
	var kept: Array = []
	for e in queue:
		if int(e["occurred_at"]) >= now - MAX_AGE_MS:
			kept.append(e)
	if kept.size() > MAX_EVENTS:
		kept = kept.slice(kept.size() - MAX_EVENTS)
	while kept.size() > 0 and JSON.stringify(kept).to_utf8_buffer().size() > MAX_QUEUE_BYTES:
		kept.pop_front()
	_losses += before - kept.size()
	_state["queue"] = kept


func _drop(ids: Array) -> void:
	var gone := {}
	for i in ids:
		gone[i] = true
	var kept: Array = []
	for e in _state["queue"]:
		if not gone.has(e["id"]):
			kept.append(e)
	_state["queue"] = kept


func _save() -> void:
	if _store != null:
		_store.save_state(_state)


func _clean_props(props: Variant) -> Dictionary:
	var out := {}
	if not (props is Dictionary):
		return out
	for k in (props as Dictionary).keys():
		if out.size() >= MAX_PROPS:
			break
		var key := str(k)
		if not ALLOWED_PROPS.has(key):
			continue
		var v: Variant = props[k]
		var t := typeof(v)
		if t == TYPE_BOOL:
			out[key] = v
		elif t == TYPE_INT or t == TYPE_FLOAT:
			if t == TYPE_FLOAT and (is_nan(v) or is_inf(v)):
				continue
			if absf(float(v)) <= 1e12:
				out[key] = v
		elif t == TYPE_STRING and not _NUMERIC_PROPS.has(key) and _code_re.search(v) != null:
			out[key] = v
	return out


func _clear_bytes(batch: Array) -> PackedByteArray:
	var body := {"app": _cfg["app"], "environment": _cfg["environment"], "platform": _cfg["platform"]}
	for field in ["version", "os", "device"]:
		var v := str(_cfg.get(field, ""))
		if v != "" and _code_re.search(v) != null:
			body[field] = v
	var locale := str(_cfg.get("locale", ""))
	if locale != "" and _full_match(_LOCALE_RE, locale):
		body["locale"] = locale
	body["sdk_version"] = SDK_VERSION
	body["events"] = batch
	return JSON.stringify(body).to_utf8_buffer()


func _name_ok(n: String) -> bool:
	return _code_re.search(n) != null


func _full_match(pattern: String, text: String) -> bool:
	var re := RegEx.new()
	re.compile(pattern)
	return re.search(text) != null


func _is_true(v: Variant) -> bool:
	return typeof(v) == TYPE_BOOL and v


func _is_uuid(text: String) -> bool:
	return _full_match("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", text)


func _utc_day(ms: int) -> String:
	return Time.get_date_string_from_unix_time(ms / 1000)


func _rejected_count(body: String) -> int:
	var parsed: Variant = JSON.parse_string(body) if body != "" else null
	if parsed is Dictionary and (parsed as Dictionary).get("rejected") is float:
		return maxi(0, int((parsed as Dictionary)["rejected"]))
	return 0


func _retry_after_ms(header: String, fallback_s: int) -> int:
	if header.is_valid_float() and float(header) > 0.0:
		return int(minf(float(header), 86400.0) * 1000.0)
	return fallback_s * 1000


func _default_now() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


func _default_rand() -> float:
	return _rng.randf()


func _default_nonce() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(12)


func _default_uuid() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = (b[6] & 0x0F) | 0x40
	b[8] = (b[8] & 0x3F) | 0x80
	var h := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]
