extends SceneTree
## Sound and haptic feedback: the game's own sounds load, every event has a haptic
## pattern, settings persist, motion.gd fires each event, and the real scene shows
## Sound and Vibration switches beside "Reduce motion".
const Feedback = preload("res://scripts/feedback.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(15.0)
	watchdog.timeout.connect(func() -> void:
		push_error("feedback test watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	if FileAccess.file_exists(Feedback.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Feedback.SETTINGS_PATH))
	Feedback._loaded = false
	Feedback.sound_on = true
	Feedback.haptics_on = true


func _run() -> void:
	_clean()
	for kind in Feedback.KINDS:
		var s: AudioStream = Feedback.stream(kind)
		expect(s != null, "%s sound loads from res://assets/sfx" % kind)
		if s != null:
			expect(s.get_length() > 0.02 and s.get_length() < 3.0, "%s sound is short (%.2fs)" % [kind, s.get_length()])
		expect(Feedback.HAPTICS.has(kind), "%s has a haptic pattern entry" % kind)

	# Settings default on, persist off, and reload.
	Feedback.load_settings()
	expect(Feedback.sound_on and Feedback.haptics_on, "sound and vibration default on")
	Feedback.set_sound(false)
	Feedback.set_haptics(false)
	Feedback._loaded = false
	Feedback.sound_on = true
	Feedback.haptics_on = true
	Feedback.load_settings()
	expect(not Feedback.sound_on and not Feedback.haptics_on, "off settings survive a restart")
	_clean()

	# motion.gd plays every event.
	var motion_src := FileAccess.get_file_as_string("res://scripts/motion.gd")
	for kind in Feedback.KINDS:
		expect(motion_src.contains('Feedback.play("%s"' % kind), "motion.gd plays %s" % kind)

	# Real scene: switches appear after the UI is built and drive the settings.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	var sound := scene.find_child("FeedbackSoundToggle", true, false) as BaseButton
	var vibration := scene.find_child("FeedbackVibrationToggle", true, false) as BaseButton
	expect(sound != null, "Sound switch is in the scene")
	expect(vibration != null, "Vibration switch is in the scene")
	if sound != null and vibration != null:
		expect(sound.button_pressed and vibration.button_pressed, "switches start on")
		expect(sound.get_parent() == vibration.get_parent(), "switches sit together")
		expect(sound.custom_minimum_size.y >= 44.0 and vibration.custom_minimum_size.y >= 44.0,
			"switches are at least 44 pt tall")
		sound.button_pressed = false
		expect(not Feedback.sound_on, "turning Sound off stops sounds")
		vibration.button_pressed = false
		expect(not Feedback.haptics_on, "turning Vibration off stops vibration")
		sound.button_pressed = true
		expect(Feedback.sound_on, "turning Sound on again works")
	Feedback.arm()
	Feedback.play("solve", scene)
	var holder := scene.find_child("FeedbackAudio", true, false)
	expect(holder != null and holder.get_child_count() == Feedback.PLAYERS, "audio players are created on first sound")
	scene.queue_free()
	await process_frame
	_clean()
	print("feedback checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
