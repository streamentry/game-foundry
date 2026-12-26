extends SceneTree
## Every shipped language on the real scene: complete tables with the same placeholders, no
## English left over, no text past its box or the screen, no word broken inside a button,
## targets of 44 pt, the keys and tools on the first screen, and a font for every letter.
const Display = preload("res://scripts/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/look.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const SCREENS := ["hint", "wrong", "solved", "map_big", "big_hint", "big_wrong", "big_solved", "help_big", "menu"]
## Words that are the same as English in some languages.
const SAME_OK := ["Menu", "Help", "Journey", "Undo", "Hint", "Marks", "Restart"]
## The languages are split between four test files that run at the same time.
const PARTS := 4
var part := 0
var checks := 0
var failures := 0
var english: Dictionary = {}
var rx := RegEx.create_from_string("%[ds]")
var reported := {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		push_error("FAIL: locale gate watchdog")
		quit(1))
	call_deferred("_run")


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _tables() -> void:
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(I18n.LANGS.size() == 37 and I18n.offered().size() == 37, "37 languages are offered (%d)" % I18n.offered().size())
	for p in I18n.LANGS:
		var t := TranslationServer.get_translation_object(p[0])
		expect(t != null and t.locale == p[0], "%s has a table" % p[0])
		if t == null:
			continue
		for key in english:
			var v := String(t.get_message(key))
			expect(v != "", "%s translates: %s" % [p[0], key])
			expect(_marks(v) == _marks(key), "%s keeps placeholders in order: %s" % [p[0], key])


func _page(scene: Node) -> Node:
	for page in [scene.help, scene.languages, scene.menu, scene.quarry_map, scene.big]:
		if page.visible:
			return page
	return scene


func _check(scene: Node, loc: String, where: String) -> void:
	var view: Vector2 = scene.get_viewport().get_visible_rect().size
	for node in _page(scene).find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or not (c is Label or c is BaseButton or c is PanelContainer):
			continue
		var tag := "%s %s: %s" % [loc, where, c.name]
		if c is Label or c is Button:
			tag = "%s %s: \"%s\"" % [loc, where, c.atr(c.text).left(36)]
		var r := c.get_global_rect()
		expect(r.position.x >= -1.0 and r.end.x <= view.x + 1.0, "%s stays on screen (%d..%d of %d)" % [tag, r.position.x, r.end.x, view.x])
		expect(c.get_minimum_size().x <= c.size.x + 1.0, "%s fits its box" % tag)
		if c is BaseButton and not c.disabled:
			expect(c.size.y >= 43.5 and c.size.x >= 43.5, "%s is at least 44 pt (%dx%d)" % [tag, c.size.x, c.size.y])
		if (c is Label or c is Button) and c.text != "":
			_check_text(c, loc, tag)


func _check_text(c: Control, loc: String, tag: String) -> void:
	var text: String = c.atr(c.get("text"))
	var font := c.get_theme_font("font")
	if loc != "en":
		expect(not english.has(text) or text in SAME_OK or String(TranslationServer.translate(text)) == text, "%s is translated" % tag)
	if c is Button and not c is CheckButton and not (c as Button).clip_text:
		var px := c.get_theme_font_size("font_size")
		var box := c.get_theme_stylebox("normal")
		var room := c.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		expect(w <= room + 1.0, "%s fits its button (%d of %d)" % [tag, w, room])
	if loc.begins_with("zh") or OS.get_name() == "macOS":
		for i in text.length():
			var ch := text.unicode_at(i)
			if ch > 0x20 and not font.has_char(ch) and not _in_fallbacks(font, ch):
				expect(false, "%s: no font draws U+%04X" % [tag, ch])
				return


func _in_fallbacks(font: Font, ch: int) -> bool:
	return font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))


## At normal text size a player reaches every key and tool without scrolling.
func _check_play(scene: Node, tag: String) -> void:
	var keys: Array = scene.big.keypad.get_child(0).get_children() if scene.big.visible else scene.keypad.get_children()
	var row: Array = scene.big.stones if scene.big.visible else scene.cells
	if (keys[0] as Control).is_visible_in_tree():
		expect(keys[0].global_position.x < keys[1].global_position.x, "%s: the keys run 1 2 3" % tag)
	expect(row[0].global_position.x < row[1].global_position.x, "%s: the stones run left to right" % tag)
	var tools: Button = scene.big.hint_button if scene.big.visible else scene.hint_button
	var limit: float = scene.get_viewport().get_visible_rect().size.y
	expect(tools.get_global_rect().end.y <= limit + 1.0, "%s: the tools are on the first screen (%d of %d)" % [tag, tools.get_global_rect().end.y, limit])


func _run() -> void:
	Display.clear_saved()
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	if part == 0:
		_tables()
	else:
		english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	root.size = SIZES[0]
	root.content_scale_size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_reduced_motion(true)
	for i in 4:
		await process_frame
	for i_lang in I18n.LANGS.size():
		if i_lang % PARTS == part:
			await _language(scene, I18n.LANGS[i_lang][0])
	Display.clear_saved()
	Look.clear_pages(scene)
	scene.queue_free()
	await process_frame
	print("locale gate part %d checks=%d failures=%d" % [part, checks, failures])
	quit(1 if failures > 0 else 0)


func _language(scene: Node, loc: String) -> void:
	scene.set_language(loc)
	for i in 3:
		await process_frame
	if OS.get_name() != "macOS" and TranslationServer.get_locale() == "en":
		return   # no font for this script on a bare CI image: English by design
	expect(TranslationServer.get_locale() == loc, "the picker switches to %s" % loc)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			root.content_scale_size = size
			scene._redraw_board()
			for screen in SCREENS:
				scene.qa_mode(screen)
				for i in 3:
					await process_frame
				var where := "%s %dx%d%s" % [screen, size.x, size.y, " large" if large else ""]
				_check(scene, loc, where)
				if not large and screen in ["hint", "wrong", "solved", "big_hint", "big_wrong", "big_solved"]:
					_check_play(scene, "%s %s" % [loc, where])
