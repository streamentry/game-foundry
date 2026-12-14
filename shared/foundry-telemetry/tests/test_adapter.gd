extends SceneTree
## The Node adapter: silent without config, off by default with config, consent writes and wipes the
## local file, and one real send attempt (worker-thread seal, HTTPRequest) against a host that
## cannot resolve ends in a scheduled retry without touching game code. No data leaves the machine.

const Telemetry := preload("../telemetry.gd")

const KEY := "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8" # test-only key from protocol/vector.json
const STATE_FILE := "user://foundry_telemetry.json"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _clean() -> void:
	for p in [STATE_FILE, STATE_FILE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	_clean()
	_helpers()
	await _without_config()
	await _with_config()
	print("test_adapter: %d checks, %d failures" % [_checks, _failures])
	_clean()
	quit(1 if _failures > 0 else 0)


func _helpers() -> void:
	_expect(Telemetry.platform_for("iOS") == "ios" and Telemetry.platform_for("Android") == "android", "mobile platform names")
	_expect(Telemetry.platform_for("macOS") == "macos" and Telemetry.platform_for("Web") == "web", "desktop and web platform names")
	_expect(Telemetry.platform_for("Linux") == "linux" and Telemetry.platform_for("Windows") == "windows", "other platform names")
	_expect(Telemetry.platform_for("Haiku") == "other", "unknown platform maps to other")
	_expect(Telemetry.os_short("18.1.2") == "18.1" and Telemetry.os_short("14") == "14", "OS version reduced to major.minor")
	_expect(Telemetry.os_short("10.0.22631 Build 5") == "10.0" and Telemetry.os_short("") == "unknown", "odd OS versions stay valid codes")
	var meta := Telemetry.runtime_metadata()
	_expect(["desktop", "mobile", "web"].has(meta["device"]), "device is a coarse class, never a model")
	_expect(not meta.has("model") and not meta.has("device_id") and not meta.has("advertising_id"), "no hardware identifiers collected")


func _without_config() -> void:
	var t := Telemetry.new()
	root.add_child(t)
	await process_frame
	_expect(not t.available(), "no build-time config: unavailable")
	t.set_consent(true)
	t.track("level_complete", {"level": 1})
	_expect(not t.consent() and t.pending() == 0, "no config: consent and tracking are no-ops")
	_expect(not FileAccess.file_exists(STATE_FILE), "no config: nothing written to disk")
	t.queue_free()
	await process_frame


func _with_config() -> void:
	OS.set_environment("FOUNDRY_TELEMETRY_ENDPOINT", "https://telemetry.example.test")
	OS.set_environment("FOUNDRY_TELEMETRY_KEY", KEY)
	OS.set_environment("FOUNDRY_TELEMETRY_APP", "com.example.testgame")
	var t := Telemetry.new()
	root.add_child(t)
	await process_frame
	_expect(t.available() and not t.consent(), "config present: available but OFF by default")
	t.track("level_complete", {"level": 1})
	await process_frame
	_expect(t.pending() == 0 and not FileAccess.file_exists(STATE_FILE), "OFF: nothing queued or stored")
	t.set_consent(true)
	_expect(t.consent() and t.pending() == 2, "consent queues first_open and session_start")
	_expect(FileAccess.file_exists(STATE_FILE), "consent persists locally")
	t.track("level_complete", {"level": 2})
	_expect(t.pending() == 3, "explicit track queued")
	# One real send attempt to an unresolvable host: seal on a worker thread, HTTPRequest, failure, backoff.
	t._flush()
	var waited := 0.0
	while (t._sealing or not t._flight.is_empty()) and waited < 15.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_expect(t._flight.is_empty() and not t._sealing, "send attempt finished within the timeout (%.1fs)" % waited)
	_expect(t.pending() == 3, "failed send keeps the events for retry")
	_expect(t.core.next_delay_ms() > 0, "failed send schedules a backed-off retry")
	t.set_consent(false)
	_expect(not t.consent() and t.pending() == 0, "opt-out empties the queue")
	_expect(not FileAccess.file_exists(STATE_FILE), "opt-out deletes the local telemetry file")
	t.queue_free()
	await process_frame
