extends SceneTree
## No sound plays on launch without a tap (QA checklist S2): loads the real main scene, waits
## through the intro for three seconds with no input, and checks that feedback.gd played
## nothing (no sound, no haptic). Then one real tap on a button does play, so the check is live.
const Feedback = preload("res://scripts/feedback.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _first_button(node: Node) -> BaseButton:
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled and not (node is CheckButton):
		return node
	for child in node.get_children():
		var hit := _first_button(child)
		if hit:
			return hit
	return null


## Every file in user:// before the test, so the taps below leave no trace for later tests.
var _before := {}


func _snapshot() -> void:
	for f in DirAccess.get_files_at("user://"):
		_before[f] = FileAccess.get_file_as_bytes("user://" + f)


func _restore() -> void:
	for f in DirAccess.get_files_at("user://"):
		if not _before.has(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	for f in _before:
		var file := FileAccess.open("user://" + f, FileAccess.WRITE)
		if file:
			file.store_buffer(_before[f])
			file.close()


func _run() -> void:
	_snapshot()
	Feedback._last_ms.clear()
	var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(app)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	expect(Feedback._last_ms.is_empty(), "nothing plays in the first 3 s without a tap (played: %s)" % str(Feedback._last_ms.keys()))
	var button := _first_button(app)
	expect(button != null, "the first screen has a button to tap")
	if button:
		button.emit_signal("button_down")  # a finger landing, as on a device
		button.emit_signal("pressed")
		for i in 5:
			await process_frame
		# Some buttons act silently (e.g. Previous on board 1); the cells on the board always
		# answer, so any tap that changes the board must have played. This only checks that
		# feedback is wired at all: something played after a tap on the screen's buttons.
		var played := not Feedback._last_ms.is_empty()
		if not played:
			var all: Array = []
			_collect(app, all)
			for b in all.slice(0, 12):
				if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled:
					b.emit_signal("button_down")
					b.emit_signal("pressed")
					for i in 3:
						await process_frame
					if not Feedback._last_ms.is_empty():
						played = true
						break
		expect(played, "a tap plays feedback, so the silence above is real")
	app.queue_free()
	await process_frame
	_restore()
	print("launch silence: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _collect(node: Node, acc: Array) -> void:
	if node is BaseButton and not (node is CheckButton):
		acc.append(node)
	for child in node.get_children():
		_collect(child, acc)
