extends SceneTree
## Haptics checks: pattern data limits, pattern copies, the should_fire truth table,
## headless safety of play(), and the Vibration setting in the settings panel.

const Haptics = preload("res://scripts/haptics.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")

const MAX_DURATION_MS: int = 40
const MAX_TOTAL_MS: int = 400

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_patterns()
	_check_pattern_copies()
	_check_should_fire()
	_check_headless()
	_check_settings_panel()
	print("Pneuma haptics: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_patterns() -> void:
	for kind in ["gate", "clear", "crash"]:
		expect(Haptics.PATTERNS.has(kind), "pattern exists: " + kind)
		var pulses: Array = Haptics.pattern(kind)
		expect(not pulses.is_empty(), "pattern is not empty: " + kind)
		var last_delay: int = -1
		var total: int = 0
		for pulse in pulses:
			var p: Array = pulse
			expect(p.size() == 3, "pulse has three numbers: " + kind)
			if p.size() != 3:
				continue
			var delay_ms: int = int(p[0])
			var duration_ms: int = int(p[1])
			var amplitude: float = float(p[2])
			expect(duration_ms > 0 and duration_ms <= MAX_DURATION_MS, "pulse duration is 1 to 40 ms: " + kind)
			expect(amplitude > 0.0 and amplitude <= 1.0, "pulse amplitude is in (0, 1]: " + kind)
			expect(delay_ms >= 0 and delay_ms > last_delay, "delays ascend from zero: " + kind)
			last_delay = delay_ms
			total = maxi(total, delay_ms + duration_ms)
		expect(total <= MAX_TOTAL_MS, "pattern fits in 400 ms: " + kind)
		expect(int((pulses[0] as Array)[0]) == 0, "first pulse starts at zero: " + kind)
	expect(Haptics.pattern("clear").size() > Haptics.pattern("gate").size() and Haptics.pattern("clear").size() > Haptics.pattern("crash").size(), "clear has the most pulses")
	expect(Haptics.pattern("nope") == [], "unknown kind gives an empty pattern")


func _check_pattern_copies() -> void:
	var before: Array = Haptics.PATTERNS["gate"].duplicate(true)
	var copy: Array = Haptics.pattern("gate")
	(copy[0] as Array)[1] = 999
	copy.append([0, 1, 0.1])
	expect(Haptics.PATTERNS["gate"] == before, "mutating a returned pattern does not change PATTERNS")


func _check_should_fire() -> void:
	expect(Haptics.should_fire(true, true), "fires when enabled on a supported platform")
	expect(not Haptics.should_fire(false, true), "does not fire when disabled")
	expect(not Haptics.should_fire(true, false), "does not fire on an unsupported platform")
	expect(not Haptics.should_fire(false, false), "does not fire when disabled and unsupported")


func _check_headless() -> void:
	expect(Haptics.platform_ok() == false, "platform is not ok in this headless run")
	expect(Haptics.play("clear", true, root) == false, "play is false headless with vibration on")
	expect(Haptics.play("clear", false, root) == false, "play is false with vibration off")


func _check_settings_panel() -> void:
	var panel = SettingsPanel.new()
	root.add_child(panel)
	var base: Dictionary = {"text_scale": 100, "pace": "normal", "reduce_motion": false, "haptics": true}
	panel.refresh(base)
	expect(panel.haptics_button.text == "Vibration: on", "button shows on when haptics is true")
	var off: Dictionary = base.duplicate(true)
	off["haptics"] = false
	panel.refresh(off)
	expect(panel.haptics_button.text == "Vibration: off", "button shows off when haptics is false")
	var missing: Dictionary = base.duplicate(true)
	missing.erase("haptics")
	panel.refresh(missing)
	expect(panel.haptics_button.text == "Vibration: on", "button shows on when the haptics key is missing")
	expect(panel.haptics_button.accessibility_name == panel.haptics_button.text, "accessible name matches the button text")

	var emitted: Array = []
	panel.haptics_chosen.connect(func(on: bool) -> void: emitted.append(on))
	panel.refresh(base)
	panel.haptics_button.pressed.emit()
	panel.refresh(off)
	panel.haptics_button.pressed.emit()
	expect(emitted.size() == 2, "pressing the haptics button emits twice")
	expect(emitted.size() == 2 and emitted[0] == false and emitted[1] == true, "pressing emits false when on and true when off")
	expect(panel.haptics_button.custom_minimum_size.y >= 56.0, "haptics button is at least 56 px tall")
	root.remove_child(panel)
	panel.free()
