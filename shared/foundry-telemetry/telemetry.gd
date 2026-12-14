extends Node
## Opt-in usage telemetry for a Godot game: one child node that owns the HTTP request, timers and
## app lifecycle hooks around telemetry_core.gd. Read README.md before using it in a shipped game.
##
## Usage (only after the owner has reconciled the store privacy declarations):
##   var telemetry := preload("res://scripts/telemetry/telemetry.gd").new()
##   add_child(telemetry)
##   if telemetry.available():                    # false when no build-time config: nothing runs
##       settings_toggle.button_pressed = telemetry.consent()
##   telemetry.set_consent(true)                  # only from an explicit player choice
##   telemetry.track("level_complete", {"level": 12})
##
## Off by default: nothing is stored or sent until set_consent(true). Without build-time config
## (res://telemetry.cfg, never committed) available() is false and every call does nothing.

const Core := preload("telemetry_core.gd")
const Store := preload("telemetry_store.gd")

const CONFIG_PATH := "res://telemetry.cfg"
const HEARTBEAT_SECONDS := 60.0
const REQUEST_TIMEOUT_SECONDS := 10.0

var core: RefCounted = null
var _store: RefCounted = null
var _http: HTTPRequest = null
var _flush_timer: Timer = null
var _heartbeat_timer: Timer = null
var _app_active := true
var _sealing := false
var _flight: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_store = Store.new()
	core = Core.new(load_config(), _store)
	if not core.available():
		return
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SECONDS
	_http.use_threads = true
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)
	_flush_timer = Timer.new()
	_flush_timer.one_shot = true
	_flush_timer.timeout.connect(_flush)
	add_child(_flush_timer)
	_heartbeat_timer = Timer.new()
	_heartbeat_timer.wait_time = HEARTBEAT_SECONDS
	_heartbeat_timer.timeout.connect(_on_heartbeat)
	add_child(_heartbeat_timer)
	if core.consent():
		_enter_foreground()


# ---- game-facing API -------------------------------------------------------------------------

func available() -> bool:
	return core != null and core.available()


func consent() -> bool:
	return core != null and core.consent()


func set_consent(on: bool) -> void:
	if not available():
		return
	if on:
		core.set_consent(true)
		_enter_foreground()
	else:
		_flush_timer.stop()
		_heartbeat_timer.stop()
		if not _flight.is_empty():
			_http.cancel_request()
		_flight = {}
		core.set_consent(false)
		_store.wipe()


func track(event_name: String, props: Dictionary = {}) -> void:
	if consent() and core.track(event_name, props):
		_schedule()


func allow_events(names: Array) -> void:
	if core != null:
		core.allow_events(names)


func pending() -> int:
	return core.pending() if core != null else 0


## For an explicit privacy action only (for example "show my telemetry id"). Never log it.
func install_id_for_privacy() -> String:
	return core.install_id_for_privacy() if core != null else ""


# ---- config ----------------------------------------------------------------------------------

## Reads res://telemetry.cfg ([telemetry] endpoint, key, kid, app, environment), written at build
## time by tools/telemetry_config.py and never committed. Debug builds also accept
## FOUNDRY_TELEMETRY_ENDPOINT / _KEY / _KID / _APP / _ENVIRONMENT from the environment.
static func load_config(path: String = CONFIG_PATH) -> Dictionary:
	var cfg := {}
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for k in ["endpoint", "key", "kid", "app", "environment"]:
			var v := str(file.get_value("telemetry", k, ""))
			if v != "":
				cfg[k] = v
	if OS.is_debug_build():
		for k in ["endpoint", "key", "kid", "app", "environment"]:
			var e := OS.get_environment("FOUNDRY_TELEMETRY_" + k.to_upper())
			if e != "":
				cfg[k] = e
	if not cfg.has("environment"):
		cfg["environment"] = "development" if (OS.is_debug_build() or OS.has_feature("editor")) else "production"
	cfg.merge(runtime_metadata(), false)
	return cfg


## Coarse, non-identifying facts: platform family, OS major.minor, device class, locale, app version.
static func runtime_metadata() -> Dictionary:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return {
		"platform": platform_for(OS.get_name()),
		"os": os_short(OS.get_version()),
		"device": "web" if OS.has_feature("web") else ("mobile" if OS.has_feature("mobile") else "desktop"),
		"locale": OS.get_locale().replace("_", "-"),
		"version": version if version != "" else "unknown",
	}


static func platform_for(os_name: String) -> String:
	match os_name:
		"iOS":
			return "ios"
		"Android":
			return "android"
		"macOS":
			return "macos"
		"Windows", "UWP":
			return "windows"
		"Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD":
			return "linux"
		"Web":
			return "web"
	return "other"


static func os_short(version: String) -> String:
	var parts := version.strip_edges().split(" ")[0].split(".")
	var out := parts[0] if parts.size() > 0 else ""
	if parts.size() > 1:
		out += "." + parts[1]
	var re := RegEx.new()
	re.compile("[^A-Za-z0-9_.-]")
	out = re.sub(out, "_", true)
	return out if out != "" else "unknown"


# ---- lifecycle -------------------------------------------------------------------------------

func _notification(what: int) -> void:
	if core == null or not core.available():
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_enter_foreground()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			_enter_background()


func _enter_foreground() -> void:
	_app_active = true
	if not consent():
		return
	core.foreground()
	_heartbeat_timer.start()
	_schedule()


func _enter_background() -> void:
	_app_active = false
	if not consent():
		return
	core.background()
	_heartbeat_timer.stop()
	_schedule()


func _on_heartbeat() -> void:
	core.heartbeat()
	_schedule()


# ---- sending (never blocks the game) ---------------------------------------------------------

func _schedule() -> void:
	if not available() or _flush_timer == null:
		return
	var delay: int = core.next_delay_ms()
	if delay < 0:
		_flush_timer.stop()
	else:
		_flush_timer.start(maxf(0.05, delay / 1000.0))


func _flush() -> void:
	if _sealing or not _flight.is_empty() or not consent():
		return
	var batch: Dictionary = core.prepare_batch()
	if batch.is_empty():
		_schedule()
		return
	_sealing = true
	WorkerThreadPool.add_task(_seal_task.bind(batch), false, "telemetry seal")


func _seal_task(batch: Dictionary) -> void:
	var body: String = core.seal_batch(batch) # pure: AES-GCM over a few KiB, off the main thread
	call_deferred("_sealed", batch, body)


func _sealed(batch: Dictionary, body: String) -> void:
	_sealing = false
	if body.is_empty() or not consent() or int(batch["generation"]) != core.generation():
		core.abort_flight(batch)
		_schedule()
		return
	var headers := PackedStringArray(["content-type: application/json"])
	var err := _http.request(core.endpoint_url(), headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		core.abort_flight(batch)
		_schedule()
		return
	_flight = batch


func _on_request_completed(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var batch := _flight
	_flight = {}
	if batch.is_empty():
		return
	var status := code if result == HTTPRequest.RESULT_SUCCESS else 0
	var retry_after := ""
	for h in headers:
		if h.to_lower().begins_with("retry-after:"):
			retry_after = h.substr(12).strip_edges()
	core.finish_flight(batch, status, retry_after, body.get_string_from_utf8())
	_schedule()
