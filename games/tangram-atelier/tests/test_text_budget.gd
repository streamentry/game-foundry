extends SceneTree
## Play-screen text budget: with the "?" sheet closed and the first-board coach done, the
## visible instruction text on the play page stays within 25 words. The title, the figure
## name and the caption are the board's labels and are not counted; buttons are not counted.
const SAVE := "user://playtest_v1.json"
const MAIN := "res://scenes/main.tscn"
const BUDGET := 25
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
		print("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _run() -> void:
	_clean()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.coach_step = scene.COACH_DONE
	scene.classic_seen = false
	scene.goto_figure(2)
	scene._refresh()
	await _settle(2)
	var words := 0
	var shown: Array[String] = []
	for node in scene.page.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree():
			continue
		if l == scene.name_label or l == scene.caption_label or l.text == "Tangram Atelier":
			continue
		if l.text.strip_edges() == "":
			continue
		var n := l.text.split(" ", false).size()
		words += n
		shown.append(l.text)
	print("TEXT_BUDGET words=%d budget=%d text=%s" % [words, BUDGET, " | ".join(shown)])
	expect(words > 0, "the play page shows some instruction text")
	expect(words <= BUDGET, "play-screen text is %d words, budget %d" % [words, BUDGET])
	scene.queue_free()
	await _settle(2)
	_clean()
	print("text budget checks=%d failures=%d words=%d" % [checks, failures, words])
	quit(1 if failures > 0 else 0)
