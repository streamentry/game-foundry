extends SceneTree
## In-game text is localizable (QA checklist Z4): every UI string comes from the string
## table `res://i18n/strings.csv` (header `keys,en`), and the layout survives text 30%
## longer. The test builds a pseudo-locale "zz" from the table — each word grows by 30%
## and each message is wrapped in ‹ › — then loads the real scene at 390×844, with and
## without Larger text, and checks:
##   1. every visible label or button text was translated (carries ‹), unless the game
##      lists it as board content in `localization_exempt()` (names, puzzle words);
##   2. nothing runs past the visible width, and buttons stay at least 44 pt tall;
##   3. no horizontal scroll bar appears.
const Display = preload("res://scripts/display.gd")
const Look = preload("res://scripts/look.gd")
const TABLE := "res://i18n/strings.csv"
const MIN_BUTTON := 44.0
var checks: int = 0
var failures: int = 0
var keys: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("pseudo locale watchdog")
		quit(1))
	call_deferred("_run")


static func expand(text: String) -> String:
	var words := text.split(" ")
	var out: PackedStringArray = []
	for word in words:
		if word.contains("%") or word.length() < 2:
			out.append(word)
		else:
			out.append(word + "m".repeat(ceili(word.length() * 0.3)))
	return "‹" + " ".join(out) + "›"


func _load_table() -> Translation:
	var file := FileAccess.open(TABLE, FileAccess.READ)
	expect(file != null, "string table %s exists" % TABLE)
	if file == null:
		return null
	var header := file.get_csv_line()
	expect(header.size() >= 2 and header[0] == "keys" and header[1] == "en", "table header is keys,en")
	var pseudo := Translation.new()
	pseudo.locale = "zz"
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or row[0].strip_edges() == "":
			continue
		expect(not keys.has(row[0]), "key is listed once: %s" % row[0].left(40))
		keys[row[0]] = true
		pseudo.add_message(row[0], expand(row[1]))
	expect(keys.size() >= 10, "table lists the UI strings (%d)" % keys.size())
	return pseudo


func _shown(control: Control) -> String:
	var raw: Variant = control.get("text")
	if raw == null:
		return ""
	var text := str(raw)
	if control.can_auto_translate():
		text = control.atr(text)
	return text


## A page behind another one is checked on its own, not through the page in front of it.
func _covered(control: Control) -> bool:
	var page: Node = control
	while page.get_parent() != null and page.get_parent().get_script() != load("res://scripts/main.gd"):
		page = page.get_parent()
	if page.get_parent() == null:
		return false
	for i in range(page.get_index() + 1, page.get_parent().get_child_count()):
		var above := page.get_parent().get_child(i)
		if above is Control and (above as Control).visible and (above as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			return true
	return false


func _wordy(text: String) -> bool:
	var regex := RegEx.create_from_string("[A-Za-z]{3,}")
	return regex.search(text) != null


## Every screen of the game, opened as a player would.
const SCREENS := ["launch", "mid", "wrong", "hint", "solved", "map", "map_big", "big", "big_hint", "big_wrong", "big_solved", "help", "help_big", "menu"]


func _check_scene(label: String) -> void:
	for screen in SCREENS:
		await _check_screen(label + ", " + screen, screen)


func _check_screen(label: String, screen: String) -> void:
	for file in DirAccess.get_files_at("user://"):
		if file.ends_with(".json") and file != "display.json":
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	TranslationServer.set_locale("zz")   # the game sets the device's language when it starts
	scene.rebuild()
	if screen != "launch":
		scene.qa_mode(screen)
	for i in range(6):
		await process_frame
	var exempt: Array = []
	if scene.has_method("localization_exempt"):
		exempt = scene.call("localization_exempt")
	var width := root.get_visible_rect().size.x
	var untranslated: PackedStringArray = []
	var wide: PackedStringArray = []
	var short: PackedStringArray = []
	for node in scene.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or _covered(control) or not (control is Label or control is BaseButton):
			continue
		var text := _shown(control)
		if text == "":
			continue
		var rest := text
		for item in exempt:
			rest = rest.replace(str(item), "")
		if not text.contains("‹") and _wordy(rest):
			untranslated.append("\"%s\"" % text.left(48))
		var rect := control.get_global_rect()
		if rect.end.x > width + 1.0 or rect.position.x < -1.0:
			wide.append("%s \"%s\" ends at %d" % [control.get_class(), text.left(30), int(rect.end.x)])
		if control is Button and rect.size.y < MIN_BUTTON:
			short.append("\"%s\" %d pt" % [text.left(30), int(rect.size.y)])
	expect(untranslated.is_empty(), "%s: every UI text comes from the table; not: %s" % [label, ", ".join(untranslated)])
	expect(wide.is_empty(), "%s: 30%% longer text fits %d pt; past the edge: %s" % [label, int(width), ", ".join(wide)])
	expect(short.is_empty(), "%s: buttons stay %d pt tall: %s" % [label, int(MIN_BUTTON), ", ".join(short)])
	for node in scene.find_children("*", "ScrollContainer", true, false):
		expect(not (node as ScrollContainer).get_h_scroll_bar().visible, "%s: no horizontal scrolling (%s)" % [label, node.name])
	Look.clear_pages(scene)
	scene.queue_free()
	await process_frame


func _run() -> void:
	var pseudo := _load_table()
	if pseudo == null:
		quit(1)
		return
	TranslationServer.add_translation(pseudo)
	TranslationServer.set_locale("zz")
	root.size = Vector2i(390, 844)
	Display.clear_saved()
	await _check_scene("normal text")
	Display.set_large_text(true)
	await _check_scene("Larger text")
	Display.clear_saved()
	TranslationServer.remove_translation(pseudo)
	TranslationServer.set_locale("en")
	print("pseudo locale checks=%d failures=%d keys=%d" % [checks, failures, keys.size()])
	quit(1 if failures > 0 else 0)
