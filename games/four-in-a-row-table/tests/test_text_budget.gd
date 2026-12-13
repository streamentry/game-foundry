extends SceneTree
## Play-first text budget at 414 x 896 with sheets closed: the play screen shows
## the title, one board label, the two seat names, numbers, one status line of at
## most 10 words, and button labels. No other instruction text. Checked on the
## first launch (with the coach), mid-game with a hint, after a win, after a draw
## and in two-player mode.
const STATUS_MAX := 10
const ALLOWED := ["Four in a Row", "You", "Computer", "Player 1", "Player 2"]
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
	for p in ["user://four_in_a_row_v1.json", "user://four_in_a_row_v1.json.tmp"]:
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
	expect(status_words <= STATUS_MAX, "%s: status line within %d words (%d: %s)" % [label, STATUS_MAX, status_words, scene.status.text])
	print("%s: status %d words" % [label, status_words])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	_audit(scene, "first board (coach)")
	scene.qa_mode("mid")
	for i in 2:
		await process_frame
	_audit(scene, "mid-game with a hint")
	scene.qa_mode("win")
	for i in 2:
		await process_frame
	scene.sheets.close_sheets()
	_audit(scene, "after a win")
	scene.qa_mode("draw")
	for i in 2:
		await process_frame
	scene.sheets.close_sheets()
	_audit(scene, "after a draw")
	scene.qa_reset(3)
	scene.set_opponent("two", 1)
	for i in 2:
		await process_frame
	_audit(scene, "two players")
	scene.set_opponent("cpu", 0)
	scene.tap_column(2)
	for i in 2:
		await process_frame
	_audit(scene, "after the computer replies")
	scene.tap_column(2)
	scene.tap_column(2)
	scene.tap_column(2)
	scene.tap_column(2)
	scene.tap_column(2)
	scene.tap_column(2)
	for i in 2:
		await process_frame
	_audit(scene, "after a refused tap")
	scene.queue_free()
	await process_frame
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
