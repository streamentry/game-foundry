extends SceneTree
## Locale gate (AGENTS.md "Localization"): every shipped language, on the real scene.
##   1. the string table is well formed: each shipped language translates every key in
##      i18n/ui/en.json with the same placeholders, in the same order; every language the
##      picker offers has a table. REQUIRE_MIN_LANGS is the enforced floor: 31 (English plus 30; more than 30 languages).
##      The picker offers every language that has a table;
##      76 ship today.
##   2. switching language through the game's own picker path (set_language) works for
##      each one, and the menu, the play screen, the bid pad, the help sheet, the last
##      trick, the hand end and the win sheet all show translated text: no English string
##      leaks through;
##   3. at 375x667 and 414x896, Larger text off and on, no text runs past its box or the
##      screen edge, names never run into their scores, and visible buttons stay at least
##      44 pt;
##   4. the fonts draw every letter shown: Chinese from the bundled subset fonts always;
##      every other script from device fonts where the platform has them (macOS here);
##   5. device-locale mapping, and a save without a "lang" key still loads (old saves).
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT := 44.0
## Enforced floor on shipped languages. Set to 31 once every language has its table.
const REQUIRE_MIN_LANGS := 31
## The release target: English plus 30 languages.
const RELEASE_LANGUAGES := 30
const PLACEHOLDER := "%0?\\d*[ds]"
var checks: int = 0
var failures: int = 0
var english: Dictionary = {}
var rx := RegEx.create_from_string(PLACEHOLDER)
var reported: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		# One line per distinct problem keeps the log readable across many languages.
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(900.0)
	watchdog.timeout.connect(func() -> void:
		push_error("locale gate watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _table_checks() -> Array:
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(english.size() > 100, "en.json lists the game's strings (%d)" % english.size())
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	var shipped := paths.size()
	expect(shipped >= REQUIRE_MIN_LANGS, "at least %d languages ship (%d)" % [REQUIRE_MIN_LANGS, shipped])
	var note := "" if shipped > RELEASE_LANGUAGES else " (translations pending)"
	print("test_locales: languages=%d%s" % [shipped, note])
	var locales: Array = []
	for path in paths:
		var t := load(path) as Translation
		expect(t != null, "translation loads: %s" % path)
		if t == null:
			continue
		locales.append(t.locale)
		expect(I18n.is_known(t.locale), "%s is a language in the list" % t.locale)
		for key in english:
			var value := String(t.get_message(key))
			expect(value != "", "%s translates %s" % [t.locale, key])
			expect(_marks(value) == _marks(english[key]), "%s keeps placeholders in order in %s" % [t.locale, key])
	for p in I18n.offered():
		expect(p[0] in locales, "picker entry %s has a table" % p[0])
	return locales


## Visible text controls under `node`, sheets included.
func _texts(node: Node) -> Array:
	var out: Array = []
	for c in node.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and (c as Control).is_visible_in_tree() and str(c.get("text")).strip_edges() != "":
			out.append(c)
	return out


func _check_screen(scene: Node, loc: String, where: String, translated: Dictionary) -> void:
	var width: float = scene.get_viewport().get_visible_rect().size.x
	var english_only: Dictionary = {}
	for key in english:
		if String(translated.get(key, english[key])) != String(english[key]):
			english_only[english[key]] = key
	for c in _texts(scene):
		var ctl := c as Control
		# What is drawn: atr() applies the control's own auto-translation, as Godot does.
		var text := ctl.atr(str(ctl.get("text"))).replace(" ✓", "")
		var r := ctl.get_global_rect()
		var tag := "%s %s: \"%s\"" % [loc, where, text.left(40)]
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (x %d..%d of %d)" % [tag, int(r.position.x), int(r.end.x), int(width)])
		expect(ctl.get_minimum_size().x <= ctl.size.x + 1.0, "%s fits its box (%d > %d)" % [tag, int(ctl.get_minimum_size().x), int(ctl.size.x)])
		if c is BaseButton and not (c as BaseButton).disabled and ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			expect(ctl.size.y + 0.5 >= MIN_PT and ctl.size.x + 0.5 >= MIN_PT, "%s is at least 44 pt (%dx%d)" % [tag, int(ctl.size.x), int(ctl.size.y)])
		if not loc.begins_with("en"):
			expect(not english_only.has(text), "%s is translated, not English" % tag)
		_check_font(ctl, text, tag)
	# Every visible button, switch, sheet and scroll area, text or not, stays on screen
	# (a long label once pushed a switch and its sheet past the edge). Decoration such as
	# the win confetti may fly off.
	for c in scene.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not (c is BaseButton or c is PanelContainer or c is ScrollContainer) or not ctl.is_visible_in_tree() or ctl.size.x <= 0.0:
			continue
		var r := ctl.get_global_rect()
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s %s: %s stays on screen (x %d..%d of %d)" % [loc, where, ctl.name, int(r.position.x), int(r.end.x), int(width)])


func _check_font(ctl: Control, text: String, tag: String) -> void:
	var font := ctl.get_theme_font("font")
	for i in text.length():
		var ch := text.unicode_at(i)
		if ch <= 0x20 or font.has_char(ch):
			continue
		# The bundled Noto Sans SC/TC promise Han letters and CJK punctuation in Chinese;
		# Hangul, kana and every other script come from the device, checked on macOS.
		var han := (ch >= 0x2E80 and ch <= 0x303F) or (ch >= 0x3400 and ch <= 0x9FFF) or (ch >= 0xF900 and ch <= 0xFAFF) or (ch >= 0xFF00 and ch <= 0xFFEF)
		var bundled := han and TranslationServer.get_locale().begins_with("zh")
		if not bundled and OS.get_name() != "macOS":
			continue  # device fonts differ by platform; checked on macOS and in captures
		var ok := font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))
		expect(ok, "%s: a font draws U+%04X" % [tag, ch])
		if not ok:
			return


## A seat name sits above its score on every plaque, so long words never run under numbers.
func _plaque_spacing(scene: Node, loc: String) -> void:
	for p in scene.hud.plaques:
		var name_r: Rect2 = (p["name"] as Control).get_global_rect()
		var num_r: Rect2 = (p["num"] as Control).get_global_rect()
		expect(name_r.position.y < num_r.position.y, "%s: a seat name sits above its score" % loc)


func _run() -> void:
	Display.clear_saved()
	var locales := _table_checks()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = SIZES[0]
	root.add_child(scene)
	await _settle(6)
	locales.sort()
	var unreadable: Array = []
	for loc in locales:
		var t := TranslationServer.get_translation_object(loc)
		var translated: Dictionary = {}
		for key in english:
			translated[key] = String(t.get_message(key)) if t != null and t.locale == loc else english[key]
		scene.set_language(loc)
		await _settle()
		if TranslationServer.get_locale() != loc and OS.get_name() != "macOS" and TranslationServer.get_locale() == "en":
			# This machine has no font for the script (a bare CI image): the game shows English
			# by design. macOS has fonts for every shipped script, so there it must switch.
			unreadable.append(loc)
			continue
		expect(TranslationServer.get_locale() == loc, "%s: the picker switches to it (got %s)" % [loc, TranslationServer.get_locale()])
		expect(scene.sheets.help_return == scene.hud.menu_btn, "%s: the menu is open again after switching" % loc)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in SIZES:
				root.size = size
				var where := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
				scene.sheets.open_menu()
				Display.apply(scene)
				await _settle()
				_check_screen(scene, loc, where + " menu", translated)
				for m in ["bid", "mid", "help", "hand", "win", "last"]:
					scene.sheets.close_sheets()
					scene.qa_mode(m)
					Display.apply(scene)
					await _settle()
					_check_screen(scene, loc, "%s %s" % [where, m], translated)
					if m == "mid":
						_plaque_spacing(scene, "%s %s" % [loc, where])
		if loc in ["en", "ar", "zh_Hant", "ta", "my"]:
			scene.sheets.open_languages()
			Display.apply(scene)
			await _settle()
			_check_screen(scene, loc, "language list", translated)
	# A device locale that ships nothing falls back to English; regional ones find their table.
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	# Right to left scripts mirror the menus; the card table keeps its seats.
	expect(I18n.direction() == Control.LAYOUT_DIRECTION_LTR or TranslationServer.get_locale().split("_")[0] in I18n.RTL,
		"the layout direction follows the language")
	# An old save has no "lang" key and must load as the device language; a saved language is kept.
	scene.save_data({"scores": [0, 0], "bags": [0, 0]})
	scene._load()
	expect(scene.lang == "", "a save without a language key loads as the device language")
	scene.save_data({"scores": [0, 0], "bags": [0, 0], "lang": "en"})
	scene._load()
	expect(scene.lang == "en", "a saved language is kept")
	Display.set_large_text(false)
	scene.set_language("")
	scene.persist()
	if not unreadable.is_empty():
		print("test_locales: no font on this machine, showed English (by design): %s" % ", ".join(unreadable))
	# Machine-independent: every character of the compiled Chinese text is in the bundled subset
	# (macOS hides a missing glyph behind system fonts; Linux CI does not).
	for pair in [["zh_Hans", "res://fonts/NotoSansSC-Spades.ttf"], ["zh_Hant", "res://fonts/NotoSansTC-Spades.ttf"]]:
		var table := TranslationServer.get_translation_object(pair[0])
		var bundled: FontFile = load(pair[1])
		var gaps := ""
		if table != null:
			for c in "".join(table.get_translated_message_list()):
				if c.unicode_at(0) > 0x20 and not bundled.has_char(c.unicode_at(0)) and not gaps.contains(c):
					gaps += c
		expect(gaps.is_empty(), "%s: bundled font covers every character (missing: %s)" % [pair[0], gaps])
	expect(not "zh_Hans" in unreadable and not "zh_Hant" in unreadable, "Chinese always draws with the bundled fonts")
	print("test_locales: %d checks, %d failures, %d locales" % [checks, failures, locales.size()])
	quit(1 if failures > 0 else 0)
