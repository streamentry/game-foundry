extends SceneTree
## Contract tests for telemetry_core.gd (default-on and opt-in policies, allowlists, bounded queue,
## retry, opt-out) with a fake clock, store and server. Most cases run the opt-in policy so each step
## starts from a known empty state; _default_on_policy covers what players get by default. The fake server decrypts the real envelope and applies the factory
## service's own validation rules, so a wire or schema drift fails here.

const Core := preload("../telemetry_core.gd")
const Wire := preload("../telemetry_wire.gd")
const Gcm := preload("../telemetry_gcm.gd")

const KEY := "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8" # test-only key from protocol/vector.json
const START := 1797163200000 # 2026-12-13T12:00:00Z
const MIN := 60000
const DAY := 86400000

class FakeStore extends RefCounted:
	var data: Dictionary = {}
	var saves := 0

	func load_state() -> Dictionary:
		return data.duplicate(true)

	func save_state(state: Dictionary) -> void:
		saves += 1
		data = JSON.parse_string(JSON.stringify(state)) # round trip like a real file

var _checks := 0
var _failures := 0
var _clock := START
var _n := 0


func _initialize() -> void:
	_unconfigured_is_silent()
	_default_on_policy()
	_off_by_default()
	_lifecycle_events()
	_allowlists()
	_envelope_and_server_rules()
	_retry_keeps_ids_and_backoff()
	_retry_after_and_permanent_errors()
	_queue_bounds()
	_prune_after_seven_days()
	_opt_out_clears_everything()
	_utc_rollover()
	_persistence()
	_batch_limits()
	print("test_core: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _cfg(extra: Dictionary = {}) -> Dictionary:
	var c := {"endpoint": "https://telemetry.example.test", "key": KEY, "kid": "v1", "app": "com.example.testgame",
		"environment": "production", "platform": "android", "version": "1.2.3", "os": "14", "device": "mobile", "locale": "en-US",
		"policy": "opt_in"}
	c.merge(extra, true)
	return c


func _new(cfg: Dictionary = {}, store: FakeStore = null, start := START) -> Array:
	_clock = start
	var s := store if store != null else FakeStore.new()
	var hooks := {
		"now_ms": Callable(self, "_h_now"),
		"uuid": Callable(self, "_h_uuid"),
		"rand": Callable(self, "_h_rand"),
		"nonce": Callable(self, "_h_nonce"),
	}
	return [Core.new(_cfg(cfg), s, hooks), s]


func _h_now() -> int:
	return _clock


func _h_uuid() -> String:
	_n += 1
	return "%08x-0000-4000-8000-%012x" % [_n, _n]


func _h_rand() -> float:
	return 0.5


func _h_nonce() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(12)
	b.fill(_n % 251)
	return b


func _names(core: RefCounted) -> Array:
	var out := []
	for e in core._state["queue"]:
		out.append(e["name"])
	return out


# What the factory service (src/factory.ts) would do with a body. Returns the inner payload or {}.
func _server_open(body: String, kid := "v1") -> Dictionary:
	var outer: Variant = JSON.parse_string(body)
	if not (outer is Dictionary) or outer.get("v") != 1.0 or outer.get("kid") != kid:
		return {}
	var nonce := Wire.b64url_decode(outer["nonce"])
	var opened := Gcm.open(Wire.b64url_decode(KEY), nonce, Wire.aad(kid), Wire.b64url_decode(outer["ciphertext"]))
	if not opened["ok"]:
		return {}
	var clear: PackedByteArray = opened["plaintext"]
	_expect(clear.size() <= 16384, "cleartext within 16 KiB")
	_expect(body.to_utf8_buffer().size() <= 32768, "outer JSON within 32 KiB")
	var inner: Variant = JSON.parse_string(clear.get_string_from_utf8())
	return inner if inner is Dictionary else {}


func _unconfigured_is_silent() -> void:
	var bad_configs := [
		{"endpoint": ""}, {"endpoint": "http://insecure.example.test"}, {"key": ""}, {"key": "short"},
		{"app": ""}, {"app": "Has Capitals"}, {"platform": "plan9"}, {"environment": "prod"}, {"kid": "bad kid!"},
		{"policy": "always"},
	]
	for extra in bad_configs:
		var r := _new(extra)
		var core: RefCounted = r[0]
		var store: FakeStore = r[1]
		core.set_consent(true)
		core.foreground()
		_expect(not core.available(), "invalid config is unavailable: %s" % str(extra))
		_expect(not core.consent() and not core.track("level_complete", {"level": 1}), "no-op without config: %s" % str(extra))
		_expect(store.saves == 0 and core.build_request().is_empty(), "nothing stored or sent without config: %s" % str(extra))
	var missing := Core.new({}, FakeStore.new())
	missing.set_consent(true)
	_expect(not missing.available() and not missing.consent(), "empty config is silent")
	var r2 := _new({"key": "", "policy": "default_on"})
	_expect(not r2[0].consent() and r2[1].saves == 0, "default-on without a key stores nothing (forks and dev builds stay dark)")


## The owner's policy (2026-12-19): a configured build sends from first launch without a prompt; the
## Settings switch turns it off for good, wiping the id and queue; turning it back on starts a new id.
func _default_on_policy() -> void:
	var plain := _cfg()
	plain.erase("policy")
	var by_default := Core.new(plain, FakeStore.new())
	_expect(by_default.consent(), "no policy in the config means default-on")
	var store := FakeStore.new()
	var a: RefCounted = _new({"policy": "default_on"}, store)[0]
	_expect(a.consent() and not a.opted_out(), "first launch starts enabled with no prompt")
	_expect(_names(a) == ["first_open"] and store.saves > 0, "first launch queues first_open and saves it")
	var install: String = a.install_id_for_privacy()
	a.foreground()
	var b: RefCounted = _new({"policy": "default_on"}, store, START + MIN)[0]
	_expect(b.consent() and b.install_id_for_privacy() == install, "restart keeps the same install id")
	_expect(_names(b).count("first_open") == 1, "restart does not queue a second first_open")
	b.set_consent(false)
	_expect(not b.consent() and b.opted_out() and b.pending() == 0, "switch off: disabled, queue empty")
	_expect(store.data.get("opted_out") == true and store.data.get("install_id") == "" and (store.data.get("queue") as Array).is_empty(),
		"switch off: only the choice stays on disk")
	_expect(not JSON.stringify(store.data).contains(install), "switch off: install id gone from disk")
	var saves_before := store.saves
	var c: RefCounted = _new({"policy": "default_on"}, store, START + 2 * MIN)[0]
	_expect(not c.consent() and c.opted_out() and c.pending() == 0, "opt-out survives a restart; default-on does not override it")
	c.foreground()
	_expect(not c.track("level_complete", {"level": 1}) and store.saves == saves_before, "after opt-out nothing is queued or written")
	_expect(c.build_request().is_empty(), "after opt-out nothing is sent")
	c.set_consent(true)
	_expect(c.consent() and not c.opted_out() and c.install_id_for_privacy() != install, "turning it back on starts a new install id")
	_expect(_names(c) == ["first_open"], "turning it back on queues first_open for the new id")
	store.data = {"consent": true, "install_id": "nope"}
	var d: RefCounted = _new({"policy": "default_on"}, store)[0]
	_expect(d.consent() and d.install_id_for_privacy() != "nope", "unreadable state under default-on starts a fresh install id")
	store.data = {"opted_out": "yes"}
	var e: RefCounted = _new({"policy": "default_on"}, store)[0]
	_expect(e.consent(), "only a real boolean opt-out counts")


func _off_by_default() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	var store: FakeStore = r[1]
	_expect(core.available() and not core.consent(), "configured but consent is off")
	core.foreground()
	core.heartbeat()
	core.background()
	_expect(not core.track("level_complete", {"level": 3}), "track refused before consent")
	_expect(store.saves == 0 and core.pending() == 0, "nothing written before consent")
	_expect(core.next_delay_ms() == -1 and core.build_request().is_empty(), "nothing scheduled or sent before consent")
	_expect(core.install_id_for_privacy() == "", "no install id before consent")


func _lifecycle_events() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	_expect(_names(core) == ["first_open"], "consent creates first_open")
	core.foreground()
	core.foreground() # idempotent
	_expect(_names(core) == ["first_open", "session_start"], "foreground creates one session_start")
	_clock += 90 * 1000
	core.background()
	core.background()
	_expect(_names(core) == ["first_open", "session_start", "session_end"], "background creates one session_end")
	var end: Dictionary = core._state["queue"][2]
	_expect(end["props"] == {"duration_seconds": 90}, "session_end carries rounded duration only")
	var start_event: Dictionary = core._state["queue"][1]
	_expect(start_event["session_id"] != "" and start_event["session_id"] == end["session_id"], "session id shared by session events")
	core.foreground()
	_expect(core._state["queue"][3]["session_id"] != start_event["session_id"], "new session gets a new random id")
	_expect(core._state["queue"][0]["session_id"] == "", "first_open before any session has no session id")
	var uuid := RegEx.new()
	uuid.compile("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
	for e in core._state["queue"]:
		_expect(uuid.search(e["id"]) != null and uuid.search(e["install_id"]) != null, "event and install ids are v4 uuids")
	# The default (real) uuid hook must also produce valid v4 ids.
	var real := Core.new(_cfg(), FakeStore.new())
	real.set_consent(true)
	_expect(uuid.search(real._state["install_id"]) != null, "default uuid generator is v4")


func _allowlists() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	_expect(not core.track("session_start"), "lifecycle names cannot be forged by the game")
	_expect(not core.track("purchase_completed", {"amount_minor": 99}), "monetisation event is not allowlisted")
	_expect(not core.track("Not a code!"), "malformed event name refused")
	_expect(not core.track("player_typed_this"), "unknown event refused")
	core.allow_events(["garden_visit", "bad name"])
	_expect(core.track("garden_visit"), "game may allowlist its own coarse event")
	_expect(not core.track("bad name"), "malformed allowlist entry ignored")
	var ok: bool = core.track("level_complete", {
		"level": 12, "result": "win", "feature": "hint", "player_name": "Alice", "email": "a@b.c",
		"note": "free text here", "step": "two words", "duration_seconds": 41.5, "currency": "USD", "amount_minor": 99,
	})
	_expect(ok, "allowlisted event queued")
	var last: Dictionary = core._state["queue"].back()
	var p: Dictionary = last["props"]
	_expect(p.get("level") == 12 and p.get("result") == "win" and p.get("feature") == "hint" and p.get("duration_seconds") == 41.5,
		"allowlisted props kept")
	_expect(not p.has("player_name") and not p.has("email") and not p.has("note"), "unlisted props dropped")
	_expect(not p.has("step"), "free text value dropped")
	_expect(not p.has("currency") and not p.has("amount_minor"), "money props are not part of the game allowlist")
	core.track("level_complete", {"level": "twelve"})
	_expect(core._state["queue"].back()["props"] == {}, "level must be numeric")
	core.track("level_complete", {"level": NAN, "duration_ms": INF, "result": true})
	_expect(core._state["queue"].back()["props"] == {"result": true}, "non-finite numbers dropped, booleans kept")
	core.track("level_complete", {"level": 1e13})
	_expect(core._state["queue"].back()["props"] == {}, "huge numbers dropped")
	var many := {}
	for k in Core.ALLOWED_PROPS:
		many[k] = 1 if Core._NUMERIC_PROPS.has(k) else "x"
	core.track("level_complete", many)
	_expect(core._state["queue"].back()["props"].size() <= 8, "at most 8 props")
	core.track("level_complete", {"result": "a".repeat(65)})
	_expect(core._state["queue"].back()["props"] == {}, "over-long string value dropped")


func _envelope_and_server_rules() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	core.foreground()
	core.track("level_complete", {"level": 4})
	_expect(core.next_delay_ms() >= 3000, "first send waits for the batching delay")
	var req: Dictionary = core.build_request()
	_expect(not req.is_empty() and req["url"] == "https://telemetry.example.test/v1/ingest", "request targets /v1/ingest")
	var inner := _server_open(req["body"])
	_expect(not inner.is_empty(), "server decrypts the envelope with the shared key and AAD")
	_expect(inner.get("app") == "com.example.testgame" and inner.get("environment") == "production" and inner.get("platform") == "android",
		"app, environment and platform present")
	_expect(inner.get("version") == "1.2.3" and inner.get("os") == "14" and inner.get("device") == "mobile" and inner.get("locale") == "en-US",
		"coarse metadata only")
	var allowed_top := ["app", "environment", "platform", "version", "os", "device", "locale", "sdk_version", "events"]
	for k in inner.keys():
		_expect(allowed_top.has(k), "no unexpected top-level field: %s" % k)
	var events: Array = inner["events"]
	_expect(events.size() == 3 and events[0]["name"] == "first_open" and events[2]["name"] == "level_complete", "events in order")
	var uuid := RegEx.new()
	uuid.compile("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
	for e in events:
		_expect(uuid.search(e["id"]) != null and uuid.search(e["install_id"]) != null, "server accepts uuids")
		_expect(float(e["occurred_at"]) <= _clock + 300000 and float(e["occurred_at"]) >= _clock - 7 * DAY, "server accepts timestamp")
		for k in e.keys():
			_expect(["id", "install_id", "session_id", "name", "occurred_at", "props"].has(k), "no unexpected event field: %s" % k)
	_expect(not req["body"].contains("example.testgame") and not req["body"].contains("level_complete"), "body is encrypted, no cleartext")
	core.finish_flight(req["batch"], 202, "", "{\"accepted\":3,\"duplicates\":0}")
	_expect(core.pending() == 0 and core.next_delay_ms() == -1, "202 clears the queue and the schedule")
	# A key of the wrong length never produces a body.
	var weak := Wire.envelope("x".to_utf8_buffer(), "AAAA", "v1", PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]))
	_expect(weak == "", "wrong key length refused")


func _retry_keeps_ids_and_backoff() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	core.foreground()
	var first: Dictionary = core.build_request()
	var ids_before: Array = first["batch"]["ids"].duplicate()
	_expect(core.build_request().is_empty(), "only one request in flight at a time")
	core.finish_flight(first["batch"], 503)
	var delay: int = core.next_delay_ms()
	_expect(delay >= 2000 and delay <= 3000, "first backoff is about 2 seconds plus jitter (%d)" % delay)
	_expect(core.build_request().is_empty(), "no retry before the backoff has passed")
	_clock += 3500
	var second: Dictionary = core.build_request()
	_expect(not second.is_empty() and second["batch"]["ids"] == ids_before, "retry preserves event ids")
	core.finish_flight(second["batch"], 0) # network error
	_expect(core.next_delay_ms() >= 4000, "second failure doubles the backoff")
	for i in 30:
		_clock += 4 * 3600 * 1000
		var q: Dictionary = core.build_request()
		if q.is_empty():
			break
		core.finish_flight(q["batch"], 503)
	_expect(core.next_delay_ms() <= 3601000, "backoff is capped at one hour plus jitter")
	_clock += 3601000
	var ok: Dictionary = core.build_request()
	core.finish_flight(ok["batch"], 202)
	_expect(core.pending() == 0, "recovers after outage")


func _retry_after_and_permanent_errors() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	core.foreground()
	var req: Dictionary = core.build_request()
	core.finish_flight(req["batch"], 429, "120")
	_expect(core.next_delay_ms() >= 120000 and core.pending() == 2, "429 honours Retry-After and keeps events")
	_clock += 120001
	req = core.build_request()
	core.finish_flight(req["batch"], 429, "garbage")
	_expect(core.next_delay_ms() >= 60000, "429 without a usable header waits 60 seconds")
	_clock += 60001
	req = core.build_request()
	core.finish_flight(req["batch"], 429, "999999999")
	_expect(core.next_delay_ms() <= 86400000, "Retry-After capped at one day")
	_clock += 86400001
	req = core.build_request()
	core.finish_flight(req["batch"], 400)
	_expect(core.pending() == 0, "400 drops the batch instead of retrying forever")
	core.foreground() # no-op, already active
	core.track("level_complete", {"level": 1})
	_clock += 10000
	req = core.build_request()
	var inner := _server_open(req["body"])
	var names := []
	for e in inner["events"]:
		names.append(e["name"])
	_expect(names.has("telemetry_queue_loss"), "dropped events are reported once as telemetry_queue_loss")
	for e in inner["events"]:
		if e["name"] == "telemetry_queue_loss":
			_expect(e["props"].get("dropped_count") == 2, "loss count is exact")
	core.finish_flight(req["batch"], 202, "", "{\"accepted\":2,\"rejected\":1}")
	_expect(core.pending() == 0, "202 with rejected events still clears the batch")


func _queue_bounds() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	for i in 600:
		core.track("level_complete", {"level": i})
	_expect(core.pending() <= 500, "queue capped at 500 events (%d)" % core.pending())
	var newest: Dictionary = core._state["queue"].back()
	_expect(newest["props"]["level"] == 599, "oldest events are dropped first, newest kept")
	var fat := {}
	for k in ["feature", "source", "achievement", "result", "reason", "error_code"]:
		fat[k] = "v".repeat(64)
	var r2 := _new()
	var big: RefCounted = r2[0]
	big.set_consent(true)
	for i in 500:
		big.track("level_complete", fat)
	var bytes := JSON.stringify(big._state["queue"]).to_utf8_buffer().size()
	_expect(bytes <= 262144, "queue stays under 256 KiB (%d bytes)" % bytes)
	_expect(big.pending() < 500 and big.pending() > 100, "byte bound trimmed the oldest events (%d kept)" % big.pending())
	var store: FakeStore = r2[1]
	_expect(JSON.stringify(store.data).to_utf8_buffer().size() < 262144 + 1024, "persisted state is bounded too")


func _prune_after_seven_days() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true) # first_open at START
	_clock += 3 * DAY
	core.track("level_complete", {"level": 1})
	_clock += 5 * DAY # first_open is now 8 days old, the level event 5
	var req: Dictionary = core.build_request()
	var inner := _server_open(req["body"])
	var names := []
	for e in inner["events"]:
		names.append(e["name"])
	_expect(not names.has("first_open") and names.has("level_complete"), "events older than 7 days are pruned before sending")


func _opt_out_clears_everything() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	var store: FakeStore = r[1]
	core.set_consent(true)
	core.foreground()
	var old_install: String = core.install_id_for_privacy()
	var req: Dictionary = core.build_request()
	var gen: int = req["batch"]["generation"]
	core.set_consent(false)
	_expect(not core.consent() and core.pending() == 0 and core.install_id_for_privacy() == "", "opt-out clears queue and install id")
	_expect(store.data.get("consent") == false and store.data.get("install_id") == "" and (store.data.get("queue") as Array).is_empty(),
		"persisted state holds no ids or events after opt-out")
	_expect(store.data.get("opted_out") == true and core.opted_out(), "the opt-out itself is remembered")
	_expect(not JSON.stringify(store.data).contains(old_install), "old install id is gone from disk")
	core.finish_flight(req["batch"], 429, "30") # late response from before the opt-out
	_expect(core.next_delay_ms() == -1 and core.build_request().is_empty(), "in-flight response after opt-out is ignored")
	_expect(core.generation() == gen + 1, "consent withdrawal bumps the generation")
	_expect(not core.track("level_complete", {"level": 1}), "no tracking after opt-out")
	core.set_consent(true)
	_expect(core.install_id_for_privacy() != old_install and core.pending() == 1, "re-enabling rotates the install id")


func _utc_rollover() -> void:
	var near_midnight := 1797206390000 # 2026-12-13T23:59:50Z
	var r := _new({}, null, near_midnight)
	var core: RefCounted = r[0]
	core.set_consent(true)
	core.foreground()
	core.heartbeat()
	_expect(not _names(core).has("active_day"), "no active_day within the same UTC day")
	_clock += 20000 # now 2026-12-14T00:00:10Z
	core.heartbeat()
	core.heartbeat()
	var count := 0
	for n in _names(core):
		if n == "active_day":
			count += 1
	_expect(count == 1, "exactly one active_day across the UTC rollover")
	core.background()
	_clock += 2 * DAY
	core.heartbeat()
	var after := 0
	for n in _names(core):
		if n == "active_day":
			after += 1
	_expect(after == 1, "heartbeat while backgrounded emits nothing")


func _persistence() -> void:
	var store := FakeStore.new()
	var a: RefCounted = _new({}, store)[0]
	a.set_consent(true)
	a.foreground()
	a.track("level_complete", {"level": 7})
	var ids_a: Array = []
	for e in a._state["queue"]:
		ids_a.append(e["id"])
	var install: String = a.install_id_for_privacy()
	# "Restart": a new core over the same file, a minute later.
	var b: RefCounted = _new({}, store, START + MIN)[0]
	_expect(b.consent() and b.install_id_for_privacy() == install, "consent and install id survive a restart")
	var ids_b: Array = []
	for e in b._state["queue"]:
		ids_b.append(e["id"])
	_expect(ids_a == ids_b, "queued events keep their ids across a restart")
	# A tampered file never crashes or lets bad data through.
	store.data["queue"].append({"id": "not-a-uuid", "name": "x y", "occurred_at": "soon"})
	store.data["queue"].append("garbage")
	var c: RefCounted = _new({}, store, START + MIN)[0]
	_expect(c.pending() == ids_a.size(), "invalid persisted events are discarded")
	var d: RefCounted = _new({}, FakeStore.new())[0]
	_expect(d.available() and not d.consent(), "fresh install starts disabled")
	store.data = {"consent": true, "install_id": "nope"}
	var e2: RefCounted = _new({}, store)[0]
	_expect(not e2.consent(), "corrupt install id means no consent is assumed")


func _batch_limits() -> void:
	var r := _new()
	var core: RefCounted = r[0]
	core.set_consent(true)
	for i in 40:
		core.track("level_complete", {"level": i})
	var req: Dictionary = core.build_request()
	_expect(req["batch"]["ids"].size() == 25, "at most 25 events per batch")
	core.finish_flight(req["batch"], 202)
	_expect(core.pending() == 16, "the rest waits for the next batch (%d)" % core.pending())
	var fat := {}
	for k in ["feature", "source", "achievement", "result", "reason", "error_code"]:
		fat[k] = "v".repeat(64)
	var r2 := _new()
	var big: RefCounted = r2[0]
	var long_name := "n".repeat(64)
	big.set_consent(true)
	big.foreground()
	big.allow_events([long_name])
	for i in 25:
		big.track(long_name, fat)
	var req2: Dictionary = big.build_request()
	var inner := _server_open(req2["body"])
	_expect(not inner.is_empty() and inner["events"].size() < 25 and inner["events"].size() >= 1, "batch shrinks to fit 16 KiB (%d events)" % inner["events"].size())
