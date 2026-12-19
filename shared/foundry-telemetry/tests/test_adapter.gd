extends SceneTree
## The Node adapter: silent without config, on by default with config, the Settings switch (auto-placed
## after the parlor-kit display toggles), opt-out that wipes and persists, and one real send attempt (worker-thread seal, HTTPRequest) against a host that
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
	t.name = "FoundryTelemetry"
	root.add_child(t)
	await process_frame
	_expect(not t.available(), "no build-time config: unavailable")
	t.set_consent(true)
	t.track("level_complete", {"level": 1})
	_expect(not t.consent() and t.pending() == 0, "no config: consent and tracking are no-ops")
	_expect(not FileAccess.file_exists(STATE_FILE), "no config: nothing written to disk")
	var box := VBoxContainer.new()
	root.add_child(box)
	var anchor := _display_toggle(box)
	await process_frame
	await process_frame
	_expect(box.get_node_or_null(Telemetry.SWITCH_NAME) == null, "no config: no switch next to the display toggles")
	_expect(Telemetry.switch_after(anchor) == null and Telemetry.switch_in(box) == null, "no config: explicit switch calls add nothing")
	box.queue_free()
	t.queue_free()
	await process_frame


## What shared/parlor-kit/display.gd builds: a toggle named DisplayHighContrastToggle in a settings column.
func _display_toggle(box: Node) -> CheckButton:
	var anchor := CheckButton.new()
	anchor.name = "DisplayHighContrastToggle"
	anchor.text = "High contrast"
	anchor.add_theme_color_override("font_color", Color("#123456"))
	box.add_child(anchor)
	var after := Button.new()
	after.name = "Done"
	box.add_child(after)
	return anchor


func _with_config() -> void:
	OS.set_environment("FOUNDRY_TELEMETRY_ENDPOINT", "https://telemetry.example.test")
	OS.set_environment("FOUNDRY_TELEMETRY_KEY", KEY)
	OS.set_environment("FOUNDRY_TELEMETRY_APP", "com.example.testgame")
	var t := Telemetry.new()
	t.name = "FoundryTelemetry"
	root.add_child(t)
	await process_frame
	_expect(t.available() and t.consent(), "config present: ON from first launch, no prompt")
	_expect(t.pending() == 2, "first launch queues first_open and session_start")
	_expect(FileAccess.file_exists(STATE_FILE), "the queue is kept locally")
	t.track("level_complete", {"level": 2})
	_expect(t.pending() == 3, "explicit track queued")
	# The switch follows the parlor-kit High contrast toggle without game code.
	var box := VBoxContainer.new()
	root.add_child(box)
	var anchor := _display_toggle(box)
	await process_frame
	await process_frame
	var sw := box.get_node_or_null(Telemetry.SWITCH_NAME) as BaseButton
	_expect(sw != null and sw.get_index() == anchor.get_index() + 1, "switch inserted right after High contrast")
	_expect(sw != null and sw.text == Telemetry.SWITCH_LABEL and sw.button_pressed, "switch reads the label and starts ON")
	_expect(sw != null and sw.get_theme_color("font_color") == Color("#123456"), "switch copies the look of the game's toggle")
	_expect(sw != null and sw.custom_minimum_size.y >= 44.0, "switch has a 44 pt touch target")
	_expect(sw != null and sw.get_combined_minimum_size().x < 280.0, "long label wraps instead of widening a 320 px column (%.0f)" % (sw.get_combined_minimum_size().x if sw else -1.0))
	_expect(Telemetry.switch_after(anchor) == sw, "a second call does not add a duplicate")
	# A game whose settings are plain buttons ("Reduce motion: off") gets a real switch in that look.
	var plain_row := VBoxContainer.new()
	root.add_child(plain_row)
	var text_toggle := Button.new()
	text_toggle.toggle_mode = true
	text_toggle.text = "Reduce motion: off"
	text_toggle.add_theme_font_size_override("font_size", 21)
	plain_row.add_child(text_toggle)
	var from_plain := Telemetry.switch_after(text_toggle)
	_expect(from_plain is CheckButton and from_plain.get_theme_font_size("font_size") == 21,
		"plain toggle anchor: a CheckButton that shows on/off, in the anchor's font size")
	plain_row.queue_free()
	# One real send attempt to an unresolvable host: seal on a worker thread, HTTPRequest, failure, backoff.
	t._flush()
	var waited := 0.0
	while (t._sealing or not t._flight.is_empty()) and waited < 15.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_expect(t._flight.is_empty() and not t._sealing, "send attempt finished within the timeout (%.1fs)" % waited)
	_expect(t.pending() == 3, "failed send keeps the events for retry")
	_expect(t.core.next_delay_ms() > 0, "failed send schedules a backed-off retry")
	# Turning the switch off while a send is in flight.
	t._flush()
	await process_frame
	sw.button_pressed = false
	_expect(not t.consent() and t.pending() == 0, "switch off empties the queue")
	_expect(t._flight.is_empty() and not t._flush_timer.time_left > 0.0, "switch off cancels the send and the schedule")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE_FILE))
	_expect(saved is Dictionary and saved.get("opted_out") == true and saved.get("install_id") == "" and (saved.get("queue") as Array).is_empty(),
		"switch off leaves only the choice on disk")
	t.queue_free()
	box.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	# "Restart": the choice holds.
	var t2 := Telemetry.new()
	t2.name = "FoundryTelemetry"
	root.add_child(t2)
	await process_frame
	_expect(t2.available() and not t2.consent() and t2.pending() == 0, "after restart it stays off")
	var box2 := VBoxContainer.new()
	root.add_child(box2)
	var plain := Telemetry.switch_in(box2)
	_expect(plain != null and not plain.button_pressed, "a plain switch shows the saved OFF state")
	plain.button_pressed = true
	_expect(t2.consent() and t2.pending() >= 1, "switching it back on starts sending again")
	t2.queue_free()
	box2.queue_free()
	await process_frame
