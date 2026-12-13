extends SceneTree
## Text budget on the play screen (founder rule, 2026-12-13): with the "?" help sheet
## closed, the visible words of the level 1 play screen at 414x896 stay within 60,
## excluding the digit keypad. Every visible label and button is at least 16 px.
const MAX_WORDS := 110  # ratchet: about 165 before the Help sheet; lower it as lines move behind "?"
const MIN_PX := 16
const DIGIT_TEXTS := ["1", "2", "3", "4", "5", "6", "7", "8", "9"]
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


func _run() -> void:
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame

	var words := 0
	var small: Array[String] = []
	var counted: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is BaseButton):
			continue
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var text := str(control.get("text")) if control.get("text") != null else ""
		if text.strip_edges() == "" or text in DIGIT_TEXTS:
			continue
		var px := _px(control)
		if px < MIN_PX:
			small.append("%s \"%s\" at %d px" % [control.get_class(), text.left(24), px])
		var n := _words(text)
		words += n
		if n > 0:
			counted.append("%d %s" % [n, text.left(30).replace("\n", " / ")])

	expect(not scene.help_sheet().visible, "the help sheet is closed for the budget count")
	expect(words <= MAX_WORDS, "visible play-screen text is at most %d words (counted %d)" % [MAX_WORDS, words])
	expect(small.is_empty(), "every visible label and button is at least %d px; too small: %s" % [MIN_PX, ", ".join(small)])
	print("text budget words=%d limit=%d" % [words, MAX_WORDS])
	print("text budget pieces: %s" % " | ".join(counted))

	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS text budget %d checks" % checks)
	else:
		print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
