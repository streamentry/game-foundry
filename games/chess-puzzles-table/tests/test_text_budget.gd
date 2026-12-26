extends SceneTree
## Play-first text budget at 414 x 896 with sheets closed: the play screen shows
## the title, one board label, numbers, one status line of at most 10 words, and
## button labels. No other instruction text. Checked on the first launch (with the
## coach), mid-puzzle with a hint, after a wrong move, and after a solve.
const STATUS_MAX := 10
## After a solve the line may hold the result, the one-sentence idea and a milestone (see main.gd).
const SOLVED_MAX := 24
const ALLOWED := ["Chess Puzzles Table"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://chess_puzzles_v1.json", "user://chess_puzzles_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _words(t: String) -> int:
	var n := 0
	for w in t.split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


## Visible label text that is not a name, number or the board label.
func _audit(scene: Node, label: String) -> void:
	var extra: Array[String] = []
	var status_words := _words(scene.status.text)
	for node in scene.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree() or l.text.strip_edges() == "" or scene.sheet_layer.is_ancestor_of(l):
			continue
		if l == scene.status or l == scene.title_sub or l.text in ALLOWED:
			continue
		if l.text.strip_edges().is_valid_int():
			continue
		extra.append(l.text)
	expect(extra.is_empty(), "%s: no instruction text beyond the status line: %s" % [label, extra])
	var limit := SOLVED_MAX if scene.sess.phase == "solved" else STATUS_MAX
	expect(status_words <= limit, "%s: status line within %d words (%d: %s)" % [label, limit, status_words, scene.status.text])
	print("%s: status %d words" % [label, status_words])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	_audit(scene, "first puzzle (coach)")
	for mode in ["mid", "select", "black", "wrong", "solved", "fork", "ending", "hold", "ending_wrong", "show", "ending_solved"]:
		scene.qa_mode(mode)
		for i in 2:
			await process_frame
		scene.sheets.close_sheets()
		_audit(scene, mode)
	scene.queue_free()
	await process_frame
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
