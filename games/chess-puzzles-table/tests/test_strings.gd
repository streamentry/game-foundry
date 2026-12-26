extends SceneTree
## Every string the game shows is a key of i18n/ui/en.json. Plays all 100 puzzles (a wrong move,
## Show me, hints, the solution), opens every sheet, and records each string passed to I18n.t
## (I18n.recording). A string that is not a key is a failure: it would reach translators without
## an entry. Also checks the strings the logic produces: the notes, the why sentences and the
## refutation texts.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const I18n = preload("res://scripts/i18n.gd")
const Session = preload("res://scripts/session.gd")
const NAME := "Chess Puzzles Table"
var checks := 0
var failures := 0
var keys: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(400.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: strings watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://chess_puzzles_v1.json", "user://chess_puzzles_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _wrong_move(p: Dictionary) -> int:
	var probe := Session.new()
	probe.start(p)
	for m in probe.legal_moves():
		if R.promo_of(m) != 0 and R.promo_of(m) != R.QUEEN:
			continue
		probe.start(p)
		if probe.play(m)["result"] == "wrong":
			return m
	return -1


func _settle(n: int = 2) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_clean()
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(table is Dictionary and table.size() > 90, "en.json lists the game's strings (%d)" % table.size())
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	I18n.recorded = {}
	I18n.recording = true
	for i in P.count():
		var p := P.get_puzzle(i)
		var tag := str(p["id"])
		scene.qa_open(tag)
		scene.hint_btn.pressed.emit()  # a hint
		scene.hint_btn.pressed.emit()
		var m := _wrong_move(p)
		if m >= 0:
			scene.tap_square(R.from_of(m))
			scene.tap_square(R.to_of(m))
			if scene.sess.phase == "wrong":
				scene.hint_btn.pressed.emit()  # Show me
				scene.key_btn.pressed.emit()  # Retry
		scene.qa_solve()
		expect(scene.sess.phase == "solved", "%s: solves through taps" % tag)
		I18n.t(scene.sess.note)
		I18n.t(P.why(p))
		I18n.t(scene.sess.why())
		for rec in [scene.sess.refutation()]:
			if rec["text"] != "":
				I18n.t(rec["text"])
	# Every sheet, with a few puzzles' worth of state behind it.
	scene.qa_open("m2-03")
	scene.sheets.open_help()
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	scene.sheets.open_list()
	scene.sheets.open_menu(true)
	scene.sheets.close_sheets()
	scene.qa_mode("help")
	scene.qa_mode("menu")
	scene.qa_mode("list")
	await _settle(3)
	I18n.recording = false
	var seen: Array = I18n.recorded.keys()
	var unknown: Array = []
	for text in seen:
		var s := String(text)
		if s == NAME or not re_letters(s):
			continue
		if not table.has(s):
			unknown.append(s)
	expect(unknown.is_empty(), "every shown string is a key of en.json: %s" % str(unknown.slice(0, 12)))
	for must in ["Show me", "Retry", "Why?", "Language", "Mate in one", "Diamonds: steps to go, ticked when done"]:
		expect(I18n.recorded.has(must) or seen.has(must), "the test reached %s" % must)
	print("test_strings: %d strings shown, %d keys in en.json" % [seen.size(), table.size()])
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_strings: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func re_letters(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			return true
	return false
