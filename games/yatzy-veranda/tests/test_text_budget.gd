extends SceneTree
## Text budget of the play screen with the help sheet closed and the coach dismissed: the
## only instruction-like text is the one status line (at most 6 words), no other label is
## a sentence, and no rule text sits on the screen. Prints the counts for the run log.
const P = preload("res://scripts/palette.gd")
const STATUS_WORDS := 6
const LABEL_WORDS := 5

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
	return text.strip_edges().split(" ", false).size()


## Every visible text on the play screen (labels and button captions) except the status line.
func _other_texts(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "Label", true, false):
		var l := node as Label
		if l.is_visible_in_tree() and l != scene.readout and l.text.strip_edges() != "":
			out.append(l.text)
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.text.strip_edges() != "":
			out.append(b.text)
	return out


func _check_state(scene: Node, label: String) -> void:
	await _settle(2)
	var status: String = scene.readout.text
	var n := _words(status)
	expect(n <= STATUS_WORDS, "%s: status line '%s' is %d words (max %d)" % [label, status, n, STATUS_WORDS])
	for t in _other_texts(scene):
		expect(_words(t) <= LABEL_WORDS, "%s: '%s' is a sentence on the play screen" % [label, t])
		expect(not String(t).contains("Tap "), "%s: no tap instruction on the play screen: %s" % [label, t])
	expect(not scene.coach_card.visible, "%s: the coach is dismissed" % label)
	print("%s: status '%s' = %d words" % [label, status, n])


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.qa_reset(3)
	scene.coach = 3
	scene.render()
	for size in [Vector2i(414, 896), Vector2i(375, 667)]:
		root.size = size
		await _settle(3)
		await _check_state(scene, "%dx%d before roll" % [size.x, size.y])
	scene.roll()
	await _check_state(scene, "after roll 1")
	scene.roll()
	await _check_state(scene, "after roll 2")
	scene.roll()
	await _check_state(scene, "after roll 3")
	scene.start_game(2, 0)
	scene.coach = 3
	scene.render()
	await _check_state(scene, "pass and play")
	scene.start_game(1, 0)
	scene.coach = 3
	scene.render()
	await _check_state(scene, "against Maren")
	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	print("PASS text budget %d checks" % checks if failures == 0 else "text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
