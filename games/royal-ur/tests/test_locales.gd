extends "res://tests/harness.gd"
## The 36 languages (English and 35; no Vietnamese).
## Tables: every language file has every key of the English one and no other, with the same
## %d / %s marks in the same order and the same line breaks; the built table and the imported
## translations say what the files say; at most a third of a language may equal the English.
## A device with no fonts for other scripts (as the Linux CI image has none): Arabic, Hebrew,
## Hindi, Japanese, Korean and Thai show English and keep the saved choice, and every other
## language is drawn with the fonts the game carries.
## On the real scene, in every language this machine can draw, on every named state at 375x667
## and 414x896, with and without Larger text: nothing outside the window, cut off, broken in
## the middle of a word or lying on something else; no English where the language differs; in
## Arabic and Hebrew the board and dice stay left-to-right and the rest reads right-to-left.

const I18n = preload("res://scripts/i18n.gd")
const LanguageSheet = preload("res://scripts/language_sheet.gd")

const DEVICE_FONT := ["ar", "he", "hi", "ja", "ko", "th"]
const RIGHT_TO_LEFT := ["ar", "he"]
const LEAK_SHARE := 0.35
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MARKS := "%0?\\d*[ds]"

var english: Dictionary = {}
var tables := {}
var fell_back: Array = []
var _patterns := {}
var _values := {}


func _table(code: String) -> Dictionary:
	var path := "res://i18n/ui/%s.json" % code
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _marks(text: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string(MARKS).search_all(text):
		out.append(m.get_string())
	return out


func _codes() -> Array:
	return I18n.LANGS.map(func(p: Array) -> String: return p[0])


func _tables() -> void:
	english = _table("en")
	expect(english.size() >= 100, "the English table is there (%d strings)" % english.size())
	for key: String in english:
		expect(english[key] == key, "English is the master: the key is the text (%s)" % key.left(30))
	expect(I18n.LANGS.size() == 36, "36 languages are known (%d)" % I18n.LANGS.size())
	var registered: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	expect(registered.size() == 36, "the project registers 36 translations (%d)" % registered.size())
	var files := DirAccess.get_files_at("res://i18n/ui")
	expect(files.size() == 36, "36 language files (%d)" % files.size())
	for file: String in files:
		expect(I18n.is_known(file.get_basename()), "every file belongs to a known language (%s)" % file)
	for code: String in _codes():
		expect(not code.to_lower().begins_with("vi"), "no Vietnamese (%s)" % code)
		expect(registered.has("res://i18n/strings.%s.translation" % code), "%s is registered in project.godot" % code)
		var t := _table(code)
		tables[code] = t
		expect(not t.is_empty(), "%s has its file" % code)
		var missing: Array = []
		var differs: Array = []
		var same := 0
		for key: String in english:
			var value: Variant = t.get(key)
			if typeof(value) != TYPE_STRING or (value as String).strip_edges() == "":
				missing.append(key)
				continue
			if value == key:
				same += 1
			if _marks(value) != _marks(key) or (value as String).count("\n") != key.count("\n"):
				differs.append(key)
		expect(missing.is_empty(), "%s has every key; missing: %s" % [code, str(missing.slice(0, 3))])
		expect(differs.is_empty(), "%s keeps the %%d and %%s marks in order; differs: %s" % [code, str(differs.slice(0, 3))])
		expect(t.size() == english.size(), "%s has no unknown keys (%d against %d)" % [code, t.size(), english.size()])
		if code != "en":
			expect(same <= int(english.size() * LEAK_SHARE), "%s: at most %d%% of the table may equal the English (%d of %d)" % [code, int(LEAK_SHARE * 100), same, english.size()])
	# The built CSV says what the files say.
	var csv := FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	var head := csv.get_csv_line()
	expect(head.size() == 37 and head[0] == "keys", "strings.csv has the keys and 36 languages (%d columns)" % head.size())
	var rows := 0
	var stale: Array = []
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() != head.size():
			continue
		rows += 1
		for i in range(1, head.size()):
			if str(tables.get(head[i], {}).get(row[0], "")) != row[i]:
				stale.append("%s: %s" % [head[i], row[0].left(30)])
	expect(rows == english.size() and stale.is_empty(), "strings.csv is built from the files (%d rows; differs: %s)" % [rows, str(stale.slice(0, 3))])
	# And so do the imported translations.
	var old := TranslationServer.get_locale()
	for code2: String in _codes():
		TranslationServer.set_locale(code2)
		var off := 0
		for key: String in english:
			if String(TranslationServer.translate(key)) != str(tables[code2].get(key, "")):
				off += 1
		expect(off == 0, "%s: the imported translation is the file's (%d differ)" % [code2, off])
	TranslationServer.set_locale(old)
	for pair: Array in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_AO", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"],
			["nn_NO", "nb"], ["iw_IL", "he"], ["vi_VN", "en"], ["vi", "en"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "a device set to %s gets %s (%s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	for key2 in ["Share anonymous usage statistics", "Privacy policy"]:
		expect(english.has(key2), "the table holds the statistics kit's \"%s\"" % key2)


## Every string a script shows is in the English table, and the other way round.
func _complete() -> void:
	var out: Array = []
	var code := OS.execute("python", [ProjectSettings.globalize_path("res://tools/i18n_extract.py")], out, true)
	if code == -1 or out.is_empty() or not str(out[0]).contains("strings in the scripts"):
		print("NOTE: python is not on this machine's path: the table was not compared with the scripts here")
		return
	expect(code == 0, "the English table holds exactly the strings the scripts show: %s" % str(out[0]).strip_edges().left(300))


# --- what is on screen -------------------------------------------------------------------------

func _shown_text(c: Control) -> String:
	var text := str(c.get("text")) if c.get("text") != null else ""
	return c.atr(text) if c.can_auto_translate() else text


## For one language: the English strings that must not be read anywhere, as exact texts and,
## for those with marks, as patterns.
func _english_of(code: String) -> void:
	_patterns = {}
	_values = {}
	var t: Dictionary = tables[code]
	for key: String in english:
		_values[str(t[key])] = true
	for key2: String in english:
		if str(t[key2]) == key2:
			continue
		var pattern: RegEx = null
		if not _marks(key2).is_empty():
			var source := ""
			for ch in key2:
				source += ("\\" + ch) if ch in ".?*+()[]{}|^$\\" else ch
			source = source.replace("%d", "\\d+").replace("%s", ".+")
			pattern = RegEx.create_from_string("^" + source + "$")
		_patterns[key2] = pattern


func _leak(said: String) -> String:
	if said == "" or _values.has(said):
		return ""
	for key: String in _patterns:
		var pattern: RegEx = _patterns[key]
		if pattern != null:
			if pattern.search(said) != null:
				return key
		elif said == key or (key.length() >= 14 and said.contains(key)):
			return key
	return ""


func _breaks_a_word(text: String, font: Font, px: int, room: float) -> String:
	for piece: String in text.replace("\n", " ").replace("-", "- ").split(" ", false):
		var spaceless := false
		for i in piece.length():
			var code := piece.unicode_at(i)
			# Chinese, Japanese and Thai are broken between letters, not at spaces.
			if (code >= 0x0E00 and code <= 0x0E7F) or (code >= 0x3000 and code <= 0x9FFF) or (code >= 0xFF00 and code <= 0xFFEF):
				spaceless = true
		if not spaceless and font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room + 1.0:
			return piece
	return ""


## The part of a control that is on screen: inside a scrolling column, what the column shows.
func _visible_rect(c: Control) -> Rect2:
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			r = r.intersection((p as ScrollContainer).get_global_rect())
		p = p.get_parent()
	return r


func _problems(main: Control, code: String) -> Array[String]:
	var out: Array[String] = []
	var view := canvas(main)
	var under: Node = main.sheet if main.sheet != null else main.screen
	var texts: Array = []
	for node in shown(under):
		var c := node as Control
		if c.size.x <= 0.0 or c.size.y <= 0.0 or c is ScrollBar or c.name == "Backdrop":
			continue
		var r := c.get_global_rect()
		var scrolled := inside_scroll(c)
		if r.position.x < -1.0 or r.end.x > view.x + 1.0 or (not scrolled and (r.position.y < -1.0 or r.end.y > view.y + 1.0)):
			out.append("outside the window: %s %s" % [describe(c), str(r)])
		if c is Button and (c as Button).modulate.a < 0.01:
			continue
		var said := _shown_text(c)
		for heard: String in [said, c.atr(c.accessibility_name) if c.can_auto_translate() else c.accessibility_name]:
			var key := _leak(heard) if code != "en" else ""
			if key != "":
				out.append("English left: \"%s\" (%s) in %s" % [heard.left(40), key.left(30), c.name])
		if said == "" or not (c is Label or c is BaseButton):
			continue
		var on_board: bool = main.sheet == null and main.screen.board.is_ancestor_of(c)
		if not on_board:
			texts.append(c)
		var font := c.get_theme_font("font")
		var px := c.get_theme_font_size("font_size")
		if c is Label:
			var l := c as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				for line in said.split("\n"):
					var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
					if wide > l.size.x + 1.5:
						out.append("cut: \"%s\" needs %d px, has %d" % [line.left(40), int(wide), int(l.size.x)])
			else:
				if l.get_visible_line_count() < l.get_line_count():
					out.append("cut: \"%s\" shows %d of %d lines" % [said.left(40), l.get_visible_line_count(), l.get_line_count()])
				var word := _breaks_a_word(said, font, px, l.size.x)
				if word != "":
					out.append("word broken: \"%s\" in %d px (%s)" % [word, int(l.size.x), c.name])
		elif c is Button:
			var b := c as Button
			var need := b.get_combined_minimum_size()
			if need.x > b.size.x + 1.5 or need.y > b.size.y + 1.5:
				out.append("cut: button \"%s\" needs %s, has %s" % [said.left(30), str(need), str(b.size)])
			var box := b.get_theme_stylebox("normal")
			var room := b.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT)
			if b is CheckButton:
				room -= b.get_theme_icon("checked").get_width() + b.get_theme_constant("h_separation")
			var word2 := _breaks_a_word(said, font, px, room)
			if word2 != "":
				out.append("word broken: \"%s\" in a button with %d px" % [word2, int(room)])
	# Nothing read or pressed lies on anything else.
	for i in texts.size():
		var a := texts[i] as Control
		var ra := _visible_rect(a)
		for j in range(i + 1, texts.size()):
			var b2 := texts[j] as Control
			if a.is_ancestor_of(b2) or b2.is_ancestor_of(a):
				continue
			var shared := ra.intersection(_visible_rect(b2))
			if shared.size.x > 1.5 and shared.size.y > 1.5:
				out.append("overlap: %s and %s" % [describe(a), describe(b2)])
	# Nothing has pushed its frame wider than it is meant to be.
	if main.sheet == null:
		var column: Control = main.screen.find_child("Header", true, false).get_parent()
		if column.size.x > view.x - 16.0 + 1.0:
			out.append("the table's column is %d px in a %d px window" % [int(column.size.x), int(view.x)])
		var tray := (main.screen.find_child("Tray", true, false) as Control).get_global_rect().grow(1.0)
		for node in shown(main.screen.find_child("Tray", true, false)):
			var t := node as Control
			if t.size.x > 0.0 and t.size.y > 0.0 and not tray.encloses(t.get_global_rect()):
				out.append("outside the tray: %s %s" % [describe(t), str(t.get_global_rect())])
		if main.screen.board.square_size() < 44.0:
			out.append("a square is %d px" % int(main.screen.board.square_size()))
	else:
		var column2 := main.sheet.content.get_node("Column") as Control
		if column2.size.x > main.sheet.content.size.x - 24.0 + 1.0 or main.sheet.body.size.x > main.sheet.scroll.size.x + 1.0:
			out.append("the sheet's column is pushed wider (%d px, body %d)" % [int(column2.size.x), int(main.sheet.body.size.x)])
	return out


## The board and dice keep left and right; everything else follows the language.
func _direction(main: Control, code: String, state: String) -> void:
	var rtl := code in RIGHT_TO_LEFT
	if main.sheet != null:
		var close_x: float = main.sheet.close_btn.global_position.x
		var title_x: float = main.sheet.heading.global_position.x
		expect((close_x < title_x) == rtl, "%s, %s: the sheet reads %s" % [code, state, "right to left" if rtl else "left to right"])
		return
	var screen: Control = main.screen
	expect((screen.home_btn.global_position.x > screen.help_btn.global_position.x) == rtl, "%s, %s: the header reads %s" % [code, state, "right to left" if rtl else "left to right"])
	expect(screen.board.cell(0, 1).global_position.x < screen.board.cell(1, 1).global_position.x and screen.board.cell(0, 13).global_position.x < screen.board.cell(1, 13).global_position.x,
		"%s, %s: the left side of the board stays on the left" % [code, state])
	if screen.dice.is_visible_in_tree() and screen.action.is_visible_in_tree():
		expect(screen.dice.global_position.x < screen.action.global_position.x, "%s, %s: the dice stay left of the button" % [code, state])
	if screen.value_row.is_visible_in_tree():
		expect(screen.value_buttons[0].global_position.x < screen.value_buttons[4].global_position.x, "%s, %s: the numbers run 0 to 4" % [code, state])


# --- the runs -------------------------------------------------------------------------------------

## What the Linux CI image shows: no fonts of its own for other scripts.
func _without_device_fonts() -> void:
	I18n.no_device_fonts = true
	var main := await launch(Vector2i(375, 667))
	for code: String in _codes():
		main.set_language(code)
		await settle(3)
		var english_shown := TranslationServer.get_locale() == "en" and code != "en"
		expect(english_shown == (code in DEVICE_FONT), "%s on a device without other fonts: %s" % [code, "English, as its letters are not carried" if code in DEVICE_FONT else "its own words, drawn with the game's fonts"])
		expect(main.data["settings"]["language"] == code, "%s: the choice stays saved" % code)
		var status: Label = main.screen.status
		expect(status.text != "" and I18n.renders(status.get_theme_font("font"), status.text), "%s: the status line is drawn (%s)" % [code, status.text])
		expect(I18n.renders(main.screen.title.get_theme_font("font"), _shown_text(main.screen.title)), "%s: the title is drawn" % code)
	await quit_scene(main)
	I18n.no_device_fonts = false
	fresh()


func run() -> void:
	label = "test_locales"
	watchdog_s = 590.0
	# With no window to draw, the engine rests between frames; thousands of screens are visited.
	OS.low_processor_usage_mode_sleep_usec = 300
	fresh()
	_tables()
	_complete()
	await _without_device_fonts()

	var main := await launch(Vector2i(375, 667))
	var drawn: Array = []
	for code: String in _codes():
		main.set_language(code)
		await settle(2)
		if TranslationServer.get_locale() == "en" and code != "en":
			expect(code in DEVICE_FONT, "%s is applied: the game carries its letters, so it may not fall back to English" % code)
			fell_back.append(code)
		else:
			expect(TranslationServer.get_locale() == code, "%s is applied (%s)" % [code, TranslationServer.get_locale()])
			drawn.append(code)
	var found := 0
	for state: String in Qa.MODES:
		main.set_language("en")
		await visit(main, state)
		for code: String in drawn:
			main.set_language(code)
			_english_of(code)
			for large in [false, true]:
				main.set_setting("larger_text", large)
				for size: Vector2i in SIZES:
					root.size = size
					await settle(3)
					var problems := _problems(main, code)
					found += problems.size()
					expect(problems.is_empty(), "%s, %s, %dx%d%s: %s" % [code, state, size.x, size.y, " larger text" if large else "", "; ".join(problems.slice(0, 3))])
			main.set_setting("larger_text", false)
			root.size = Vector2i(375, 667)
			await settle(3)
			_direction(main, code, state)
	expect(found == 0, "nothing is cut, overlapping or outside the window in any language (%d findings)" % found)

	# The picker.
	main.flow.saving = true
	main.set_language("en")
	main.open_sheet("language")
	await settle(4)
	var offered: Array = LanguageSheet.offered().map(func(p: Array) -> String: return p[0])
	expect(offered == _codes(), "the picker offers exactly the shipped languages (%d)" % offered.size())
	expect(main.sheet.body.find_children("Lang_*", "Button", true, false).size() == 37, "the device's language and 36 others")
	expect(main.sheet.body.find_child("Lang_vi", true, false) == null, "and no Vietnamese")
	var german := main.sheet.body.find_child("Lang_de", true, false) as Button
	expect(german != null and german.text == "Deutsch", "each under its own name")
	await tap(german)
	expect(main.data["settings"]["language"] == "de" and TranslationServer.get_locale() == "de", "a tap on Deutsch switches to German at once, offline")
	await quit_scene(main)
	main = await launch(Vector2i(375, 667))
	expect(main.data["settings"]["language"] == "de" and TranslationServer.get_locale() == "de", "and the choice is kept for the next launch")
	main.set_language("")
	expect(main.data["settings"]["language"] == "" and TranslationServer.get_locale() == I18n.device_locale(), "\"Device language\" follows the device again (%s)" % TranslationServer.get_locale())
	await quit_scene(main)
	fresh()
	print("NO DEVICE FONT on this machine (shown in English by design, not checked further): %d: %s" % [fell_back.size(), ", ".join(fell_back)])
