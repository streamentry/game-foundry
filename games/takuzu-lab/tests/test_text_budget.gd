extends SceneTree
## Text budget on the play screen (founder rule, 2026-12-13): with the "?" help sheet
## closed, the visible words of the first journey board (level 1) stay within MAX_WORDS.
## No single visible label holds a rule paragraph (over MAX_LABEL_WORDS words), the rules
## sentence and the how-to-tap line are not on the play screen, and every visible label
## and button is at least MIN_PX px. Digit texts (the keypad-free board) are not counted.
const Store = preload("res://scripts/progress_store.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MAX_WORDS := 59  # ratchet: 98 words before the help sheet moved the rules behind "?"; 53 + the 6-word first-move coach line; lower it as more moves
const MAX_LABEL_WORDS := 14
const MIN_PX := 16
const BANNED_ON_PLAY := ["Balance the two tokens", "Never place three", "Tap: blank", "→", "Small squares", "BALANCE IN EVERY LINE"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(30.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
		quit(1))
	call_deferred("_run")


## A word is a run of text that holds a letter or a digit; bare symbols such as "/" or "•" do not count.
func _words(text: String) -> int:
	var count := 0
	for token in text.replace("\n", " ").split(" ", false):
		for i in range(token.length()):
			var ch: String = token[i]
			if ch.to_lower() != ch.to_upper() or ch.is_valid_int():
				count += 1
				break
	return count


func _px(control: Control) -> int:
	return control.get_theme_font_size("font_size")


func _clean() -> void:
	DailyBoard.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Store.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))


func _settle(frames: int = 6) -> void:
	for i in range(frames):
		await process_frame


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle()
	scene._open_level(1)
	await _settle()

	var words := 0
	var small: Array[String] = []
	var long_labels: Array[String] = []
	var banned: Array[String] = []
	var counted: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is BaseButton):
			continue
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var text := str(control.get("text")) if control.get("text") != null else ""
		if text.strip_edges() == "" or text.is_valid_int():
			continue
		var px := _px(control)
		if px < MIN_PX:
			small.append("%s \"%s\" at %d px" % [control.get_class(), text.left(24), px])
		var n := _words(text)
		words += n
		if control is Label and n > MAX_LABEL_WORDS:
			long_labels.append("\"%s\" (%d words)" % [text.left(40), n])
		for phrase in BANNED_ON_PLAY:
			if text.contains(phrase):
				banned.append("\"%s\"" % text.left(40))
		if n > 0:
			counted.append("%d %s" % [n, text.left(30).replace("\n", " / ")])

	expect(not scene.help_sheet().visible, "the help sheet is closed for the budget count")
	expect(words <= MAX_WORDS, "visible play-screen text is at most %d words (counted %d)" % [MAX_WORDS, words])
	expect(long_labels.is_empty(), "no visible label holds more than %d words; too long: %s" % [MAX_LABEL_WORDS, ", ".join(long_labels)])
	expect(banned.is_empty(), "the rules sentence and the tap line are not on the play screen; found: %s" % ", ".join(banned))
	expect(scene.status_label.text == tr("Tap a square to place a ring."), "first journey board shows the one-line tap coach before the first move")
	var n: int = scene.board.size()
	var pressed := false
	for i in range(n * n):
		if not pressed and int(scene.board[i / n][i % n]) == -1:
			scene._press_cell(i / n, i % n)
			pressed = true
	await _settle()
	expect(scene.status_label.text != tr("Tap a square to place a ring."), "the tap coach clears after the first move")
	expect(small.is_empty(), "every visible label and button is at least %d px; too small: %s" % [MIN_PX, ", ".join(small)])
	print("text budget words=%d limit=%d" % [words, MAX_WORDS])
	print("text budget pieces: %s" % " | ".join(counted))

	scene.queue_free()
	await process_frame
	_clean()
	if failures == 0:
		print("PASS text budget %d checks" % checks)
	else:
		print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
