extends SceneTree
## Locale gate (AGENTS.md "Localization"): every shipped language, on the real scene.
##   1. the string table is well formed: each shipped language translates every key in
##      i18n/ui/en.json with the same placeholders, in the same order; every language the
##      picker offers has a table. Languages in the roster without a table yet are reported
##      as INFO (not shipped); the 30-language release target is reported, not enforced,
##      until translations land;
##   2. switching language through the game's own picker path (set_language) works for
##      each one, and the menu (with Journey), the mid-board play screen with a lit hint,
##      the help sheet with "Why?", a lost board with its reason, a won board with its
##      milestone line and flag mode all show translated text: no English string leaks through;
##   3. at 375x667 and 414x896, Larger text off and on, no text runs past its box or the
##      screen edge, and visible buttons stay at least 44 pt;
##   4. the fonts draw every letter shown: Chinese from the bundled subset fonts always;
##      every other script from device fonts where the platform has them (macOS here).
##   5. device-locale mapping, and a save without a "lang" key still loads (old saves).
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const R = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT := 44.0
const RELEASE_LANGUAGES := 30
const PLACEHOLDER := "%0?\\d*[ds]"
const SAVE := "user://mine_sweep_v1.json"
## Screens checked for every language, in order. "milestone" is a won board that earns a badge line.
const MODES := ["mid", "help", "lose", "win", "milestone", "flagmode"]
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
	# The device language is not what this gate measures: it sets each language itself.
	I18n.forced_device = "en"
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
	print("test_locales: %d languages shipped (release target %d)" % [paths.size(), RELEASE_LANGUAGES])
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
	for p in I18n.LANGS:
		if not p[0] in locales:
			print("test_locales: INFO %s has no table yet (not shipped, not offered)" % p[0])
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
	# Every visible button, switch, sheet and scroll area, text or not, stays on screen.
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


## Puts the scene on one of MODES. "milestone" wins a board that is the tenth solved on this device.
func _setup(scene: Node, mode: String) -> void:
	if mode == "milestone":
		Milestones.clear_all()
		for i in 9:
			Milestones.record("warm-%d" % i, R.JOURNEY_TOTAL)
		scene.qa_mode("win")
		return
	scene.qa_mode(mode)


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://milestones.json", "user://milestones.json.tmp",
			"user://daily.json", "user://daily.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	Display.clear_saved()
	_clean()
	var locales := _table_checks()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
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
		expect(scene.sheets.help_return == scene.menu_btn, "%s: the menu is open again after switching" % loc)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in SIZES:
				root.size = size
				var where := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
				scene.sheets.open_menu()
				Display.apply(scene)
				await _settle()
				_check_screen(scene, loc, where + " menu", translated)
				for m in MODES:
					scene.sheets.close_sheets()
					_setup(scene, m)
					Display.apply(scene)
					await _settle()
					if m == "milestone":
						expect(scene.milestone_line != "", "%s: a tenth board shows its badge line" % loc)
					_check_screen(scene, loc, "%s %s" % [where, m], translated)
				# The help sheet must still explain itself after the play screen was redrawn.
				scene.sheets.open_help()
				Display.apply(scene)
				await _settle()
				_check_screen(scene, loc, where + " help again", translated)
		if loc == "en":
			scene.sheets.open_languages()
			Display.apply(scene)
			await _settle()
			_check_screen(scene, loc, "language list", translated)
	# A device locale that ships nothing falls back to English; regional ones find their table.
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	# An old save has no "lang" key and must load as the device language; a saved language is kept.
	scene.save_data({"board_no": [1, 1, 1], "solved": []})
	scene._load()
	expect(scene.lang == "", "a save without a language key loads as the device language")
	scene.save_data({"board_no": [1, 1, 1], "solved": [], "lang": "en"})
	scene._load()
	expect(scene.lang == "en", "a saved language is kept")
	Display.set_large_text(false)
	scene.set_language("")
	scene.persist()
	if not unreadable.is_empty():
		print("test_locales: no font on this machine, showed English (by design): %s" % ", ".join(unreadable))
	expect(not "zh_Hans" in unreadable and not "zh_Hant" in unreadable, "Chinese always draws with the bundled fonts")
	print("test_locales: %d checks, %d failures, %d locales" % [checks, failures, locales.size()])
	quit(1 if failures > 0 else 0)
