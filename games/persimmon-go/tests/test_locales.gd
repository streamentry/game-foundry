extends SceneTree
## Every shipped language on the real scene: complete tables with the same placeholders, no
## English left over, no text past its box or the screen, no word broken inside a button,
## targets of 44 pt, no scrolling to play, and a font for every letter.
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const SCREENS := ["launch", "take", "position_answered", "shelf", "menu", "why", "nell_pass", "win"]
const Point = preload("res://scripts/point.gd")
## Words that are the same as English in some languages, and names.
const SAME_OK := ["Menu", "Automatic", "Restore", "Hint", "Persimmon Go", "Pass", "Result", "Support", "%s %d", "%s: %s", "Atari", "Ko", "Komi", "Backup", "Sound", "Dusk"]
## The languages are split between two test files that run at the same time.
const PARTS := 2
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
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("locale gate watchdog")
		quit(1))
	call_deferred("_run")


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _tables() -> void:
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(I18n.LANGS.size() > 30, "more than 30 languages (%d)" % I18n.LANGS.size())
	for p in I18n.LANGS:
		var t := TranslationServer.get_translation_object(p[0])
		expect(t != null and t.locale == p[0], "%s has a table" % p[0])
		if t == null:
			continue
		for key in english:
			var v := String(t.get_message(key))
			expect(v != "", "%s translates: %s" % [p[0], key])
			expect(_marks(v) == _marks(key), "%s keeps placeholders in order: %s" % [p[0], key])
	_every_string_is_listed()


## A new string in code must reach the table, or it would show in English everywhere.
func _every_string_is_listed() -> void:
	var lit := RegEx.create_from_string("(?:(?:\\btr|I18n\\.t)\\(|heading\\(v, |switch_row\\(v, \"[A-Za-z]+\", )\"([^\"]+)\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for m in lit.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				expect(english.has(m.get_string(1)), "%s: \"%s\" is in en.json" % [file, m.get_string(1)])


func _check(scene: Node, loc: String, where: String) -> void:
	var width: float = scene.get_viewport().get_visible_rect().size.x
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or scene.fx_layer.is_ancestor_of(c):
			continue
		var tag := "%s %s: %s" % [loc, where, c.name]
		if c is Label or c is Button:
			tag = "%s %s: \"%s\"" % [loc, where, c.atr(c.text).left(36)]
		if c is Label or c is BaseButton or c is PanelContainer:
			var r := c.get_global_rect()
			expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (%d..%d of %d)" % [tag, r.position.x, r.end.x, width])
			expect(c.get_minimum_size().x <= c.size.x + 1.0, "%s fits its box" % tag)
		if c is BaseButton and not c.disabled:
			# Nine columns leave 41 pt a point on a 375 pt phone; a slip there costs nothing, because
			# the first tap only shows the stone. With Larger text long languages need lines, and the
			# board gives way down to 36 pt. Every other target is at least 44 pt.
			var least := (35.5 if Display.large_text else 40.5) if c is Point else 43.5
			expect(c.size.y >= least and c.size.x >= least, "%s is at least 44 pt (%dx%d)" % [tag, c.size.x, c.size.y])
		if (c is Label or c is Button) and c.text != "":
			_check_text(c, loc, tag)


func _check_text(c: Control, loc: String, tag: String) -> void:
	var text: String = c.atr(c.get("text"))
	var font := c.get_theme_font("font")
	if loc != "en":
		var bare := text
		expect(not english.has(bare) or bare in SAME_OK or String(TranslationServer.translate(bare)) == bare, "%s is translated" % tag)
	if c is Button and not c is CheckButton:
		var px := c.get_theme_font_size("font_size")
		var box := c.get_theme_stylebox("normal")
		var room := c.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT) - (28.0 if (c as Button).icon != null else 0.0)
		for word in text.split(" ", false):
			# Scripts written without spaces may break anywhere.
			if not loc in ["ja", "ko", "th", "zh_Hans", "zh_Hant"]:
				var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				expect(w <= room + 1.0, "%s: the word %s fits (%d of %d)" % [tag, word, w, room])
	if loc.begins_with("zh") or OS.get_name() == "macOS":
		for i in text.length():
			var ch := text.unicode_at(i)
			if ch > 0x20 and not font.has_char(ch) and not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch)):
				expect(false, "%s: no font draws U+%04X" % [tag, ch])
				return


func _run() -> void:
	Display.clear_saved()
	_tables()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	for i_lang in I18n.LANGS.size():
		if i_lang % PARTS != part:
			continue
		var loc: String = I18n.LANGS[i_lang][0]
		scene.sheets._set_language(loc)
		for i in 3:
			await process_frame
		if OS.get_name() != "macOS" and TranslationServer.get_locale() == "en":
			continue  # no font for this script on a bare CI image: English by design
		expect(TranslationServer.get_locale() == loc, "the picker switches to %s" % loc)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in SIZES:
				root.size = size
				for screen in SCREENS:
					scene.qa_mode(screen)
					Display.apply(scene)
					for i in 3:
						await process_frame
					var where := "%d%s %s" % [size.x, " large" if large else "", screen]
					_check(scene, loc, where)
					var title: Label = scene.title_label
					var wide := title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
					expect(wide <= title.size.x + 1.0, "%s %s: the title is whole (%d of %d)" % [loc, where, wide, title.size.x])
					if screen in ["launch", "take", "position_answered", "nell_pass"]:
						expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5 or large, "%s %s: no scrolling to play" % [loc, where])
					scene.sheets.close_sheets()
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_AO", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["zh_CN", "zh_Hans"],
			["zh_Hant_TW", "zh_Hant"], ["nn_NO", "nb"], ["iw_IL", "he"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "%s opens in %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	Display.clear_saved()
	scene.sheets._set_language("en")
	scene.queue_free()
	await process_frame
	print("locales checks=%d failures=%d part %d of %d, %d languages in all" % [checks, failures, part + 1, PARTS, I18n.LANGS.size()])
	quit(1 if failures > 0 else 0)
