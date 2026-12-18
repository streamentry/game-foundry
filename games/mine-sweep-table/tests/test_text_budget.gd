extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Play-first text budget with sheets closed: the play screen shows the title, one board label,
## numbers, one status line of at most 10 words, and button labels. No rule paragraphs, legends or
## "tap X then Y" instructions. Checked on the first launch (with the coach), mid-board with a hint,
## in Flag mode, on the biggest board, after a lost board and after a win.
const STATUS_MAX := 10
const ALLOWED := ["Minesweeper"]
const TOTAL_MAX := 18   # words in all visible labels together: title, board label, status, counter
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _words(t: String) -> int:
	var n := 0
	for w in t.split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


func _audit(scene: Node, label: String) -> void:
	var extra: Array[String] = []
	var total := 0
	var status_words := _words(scene.status.text)
	for node in scene.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree() or l.text.strip_edges() == "" or scene.sheet_layer.is_ancestor_of(l):
			continue
		total += _words(l.text)
		if l == scene.status or l == scene.title_sub or l.text in ALLOWED:
			continue
		if l.text.strip_edges().is_valid_int():
			continue
		extra.append(l.text)
	expect(extra.is_empty(), "%s: no instruction text beyond the status line: %s" % [label, extra])
	expect(status_words <= STATUS_MAX, "%s: status line within %d words (%d: %s)" % [label, STATUS_MAX, status_words, scene.status.text])
	expect(total <= TOTAL_MAX, "%s: %d visible words in all" % [label, total])
	print("%s: status %d words, %d visible words" % [label, status_words, total])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	_audit(scene, "first board (coach 1)")
	scene.coach_step = 1
	scene.render()
	_audit(scene, "coach 2")
	scene.coach_step = 2
	scene.render()
	_audit(scene, "coach 3")
	for mode in ["mid", "flagmode", "adv_mid", "lose", "win"]:
		scene.qa_mode(mode)
		for i in 3:
			await process_frame
		scene.sheets.close_sheets()
		scene.render()
		_audit(scene, mode)
	for note in ["Lift the flag first.", "Dig once, then place flags.", "No square is certain yet.", "This 2 needs 2 more flags.",
			"Too many flags around this 2.", "Nothing left to open here.", "More flags than mines."]:
		scene.qa_mode("mid")
		scene.note = note
		scene.render()
		expect(_words(scene.status.text) <= STATUS_MAX, "note within %d words: %s" % [STATUS_MAX, note])
	scene.queue_free()
	await process_frame
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
