extends SceneTree
## Text budget of the play screen with the help sheet closed and the coach dismissed: the
## one status line (the narration) is at most 12 words and holds no "Tap" instruction, no
## other label or button is a sentence, and no rule text sits on the screen. Prints the
## counts for the run log.
const STATUS_WORDS := 12
const LABEL_WORDS := 6

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in range(frames):
		await process_frame


func _words(text: String) -> int:
	var n := 0
	for w in text.strip_edges().split(" ", false):
		if w != "·":
			n += 1
	return n


func _other_texts(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "Label", true, false):
		var l := node as Label
		if l.is_visible_in_tree() and l != scene.narration_label and l.text.strip_edges() != "":
			out.append(l.text)
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.text.strip_edges() != "":
			out.append(b.text)
	return out


func _check_state(scene: Node, label: String) -> void:
	await _settle(2)
	var status: String = scene.narration_label.text
	var n := _words(status)
	expect(n <= STATUS_WORDS, "%s: status line '%s' is %d words (max %d)" % [label, status, n, STATUS_WORDS])
	expect(not status.contains("Tap "), "%s: no tap instruction in the status line: %s" % [label, status])
	for t in _other_texts(scene):
		if scene.coach_panel.visible and (t == scene.coach_label.text):
			continue
		expect(_words(t) <= LABEL_WORDS, "%s: '%s' is a sentence on the play screen" % [label, t])
	expect(not scene.coach_panel.visible, "%s: the coach is dismissed" % label)
	print("%s: status '%s' = %d words" % [label, status, n])


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.qa_reset(3)
	scene.coach_step = scene.COACH_DONE
	scene.render()
	for size in [Vector2i(414, 896), Vector2i(375, 667)]:
		root.size = size
		await _settle(3)
		await _check_state(scene, "%dx%d opening" % [size.x, size.y])
	scene._hint()
	await _check_state(scene, "after a hint")
	scene.preview_pref = true
	scene._on_pit(int(scene.hint_pit))
	await _check_state(scene, "landing preview")
	scene._on_pit(int(scene.hint_pit))
	await _check_state(scene, "after your move")
	scene.qa_play_moves(4)
	await _check_state(scene, "a few moves later")
	scene._undo()
	await _check_state(scene, "after undo")
	scene._new_game_pressed()
	await _check_state(scene, "start over asked")
	scene.confirm_new = false
	scene.choose_opponent(3)
	scene.play_again()
	scene.coach_step = scene.COACH_DONE
	scene.render()
	await _check_state(scene, "two players")
	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	print("PASS text budget %d checks" % checks if failures == 0 else "text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
