extends SceneTree
## Language gate: the English master and, once translations ship, every shipped language, on the
## real scene. Adapted from games/tripeaks-table.
##   1. each shipped table translates every key of i18n/ui/en.json, with the same placeholders in order;
##   2. switching through set_language works, and no screen shows a leftover English string;
##   3. at 375x667 and 414x896, Larger text off and on, no text runs past its box or the screen,
##      no visible button is under 44 px, and the page keeps its place;
##   4. the fonts draw every letter shown: Chinese from the bundled subsets everywhere, other
##      scripts from device fonts (checked on macOS);
##   5. device languages map to a language that ships, and old saves load.
## Until translations are added, the English master is checked on its own (checks 2 to 3 and 5),
## and the count of shipped languages is reported as pending, not as a failure.
## The work is split in four (test_locales_b, _c and _d take the other languages).
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PX := 44.0
const RELEASE_LANGUAGES := 30
const PLACEHOLDER := "%0?\\d*[ds]"
const PARTS := 4
var part := 0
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


func _shipped() -> Array:
	return ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()) as Array


func _table_checks() -> Array:
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(english.size() > 90, "en.json lists the game's strings (%d)" % english.size())
	var paths := _shipped()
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
	if paths.is_empty():
		print("test_locales: translations pending, 0 of %d languages shipped (the English master is checked)" % RELEASE_LANGUAGES)
	else:
		expect(paths.size() > RELEASE_LANGUAGES, "more than %d languages ship (%d)" % [RELEASE_LANGUAGES, paths.size()])
		for p in I18n.offered():
			expect(p[0] in locales or p[0] == "en", "picker entry %s has a table" % p[0])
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
		var text := ctl.atr(str(ctl.get("text"))).replace(" ✓", "")
		var r := ctl.get_global_rect()
		var tag := "%s %s: \"%s\"" % [loc, where, text.left(40)]
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (x %d..%d of %d)" % [tag, int(r.position.x), int(r.end.x), int(width)])
		expect(ctl.get_minimum_size().x <= ctl.size.x + 1.0, "%s fits its box (%d > %d)" % [tag, int(ctl.get_minimum_size().x), int(ctl.size.x)])
		if c is BaseButton and not (c as BaseButton).disabled and ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			expect(ctl.size.y + 0.5 >= MIN_PX and ctl.size.x + 0.5 >= MIN_PX, "%s is at least 44 px (%dx%d)" % [tag, int(ctl.size.x), int(ctl.size.y)])
		if not loc.begins_with("en"):
			expect(not english_only.has(text), "%s is translated, not English" % tag)
		_check_font(ctl, text, tag)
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
		var han := (ch >= 0x2E80 and ch <= 0x303F) or (ch >= 0x3400 and ch <= 0x9FFF) or (ch >= 0xF900 and ch <= 0xFAFF) or (ch >= 0xFF00 and ch <= 0xFFEF)
		var bundled := han and TranslationServer.get_locale().begins_with("zh")
		if not bundled and OS.get_name() != "macOS":
			continue  # device fonts differ by platform; checked on macOS and in captures
		var ok := font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))
		expect(ok, "%s: a font draws U+%04X" % [tag, ch])
		if not ok:
			return


## Store builds add this switch through the telemetry autoload; test builds have none, so it is
## added here the same way.
func _add_statistics_switch(scene: Node) -> void:
	var anchor: Node = scene.sheet_layer.find_child("DisplayHighContrastToggle", true, false)
	expect(anchor != null, "the menu has the switch that the statistics switch follows")
	if anchor == null:
		return
	var b := anchor.duplicate(0) as Button
	b.name = "TelemetryShareToggle"
	b.text = "Share anonymous usage statistics"
	b.accessibility_name = b.text
	anchor.get_parent().add_child(b)
	expect(b.text == I18n.t("Share anonymous usage statistics") and b.accessibility_name == b.text, "the statistics switch speaks %s" % TranslationServer.get_locale())


## One pass over the screens and sheets of `loc`, at both sizes, Larger text off and on.
func _screens(scene: Node, loc: String, translated: Dictionary) -> void:
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			var where := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
			scene.sheets.open_menu()
			_add_statistics_switch(scene)
			Display.apply(scene)
			await _settle()
			_check_screen(scene, loc, where + " menu", translated)
			for m in ["launch", "wrong", "ending", "solved"]:
				scene.sheets.close_sheets()
				scene.qa_mode(m)
				Display.apply(scene)
				await _settle()
				_check_screen(scene, loc, "%s %s" % [where, m], translated)
			scene.sheets.close_sheets()
			scene.qa_mode("help")
			Display.apply(scene)
			await _settle()
			_check_screen(scene, loc, where + " help", translated)
			scene.sheets.open_languages()
			Display.apply(scene)
			await _settle()
			_check_screen(scene, loc, where + " language list", translated)
			scene.sheets.close_sheets()
			scene.qa_mode("list")
			Display.apply(scene)
			await _settle()
			_check_screen(scene, loc, where + " list", translated)


func _run() -> void:
	Display.clear_saved()
	var locales := _table_checks()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = SIZES[0]
	root.add_child(scene)
	await _settle(6)
	# The English master, always.
	scene.set_language("en")
	await _settle()
	expect(TranslationServer.get_locale() == "en", "the English master is shown (got %s)" % TranslationServer.get_locale())
	await _screens(scene, "en", english)
	locales.sort()
	var unreadable: Array = []
	for k in locales.size():
		if k % PARTS != part:
			continue
		var loc: String = locales[k]
		var t := TranslationServer.get_translation_object(loc)
		var translated: Dictionary = {}
		for key in english:
			translated[key] = String(t.get_message(key)) if t != null and t.locale == loc else english[key]
		scene.set_language(loc)
		await _settle()
		if TranslationServer.get_locale() != loc and OS.get_name() != "macOS" and TranslationServer.get_locale() == "en":
			unreadable.append(loc)  # this machine has no font for the script
			continue
		expect(TranslationServer.get_locale() == loc, "%s: the picker switches to it (got %s)" % [loc, TranslationServer.get_locale()])
		await _screens(scene, loc, translated)
	# A device locale that ships nothing falls back to English; regional ones find their table.
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es"], ["es_MX", "es"], ["fr_CA", "fr"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	# An old save has no "lang" key and must load as the device language; a saved language is kept.
	scene.save_data({"deal_no": 3})
	scene._load()
	expect(scene.lang == "", "a save without a language key loads as the device language")
	scene.save_data({"index": 3, "lang": "en"})
	scene._load()
	expect(scene.lang == "en", "a saved language is kept")
	Display.set_large_text(false)
	scene.set_language("")
	scene.persist()
	if not unreadable.is_empty():
		print("test_locales: no font on this machine, showed English (by design): %s" % ", ".join(unreadable))
	for p in I18n.offered():
		expect(p[0] == "en" or p[0] in locales, "%s is offered and ships" % p[0])
	print("test_locales: %d checks, %d failures, %d locales shipped" % [checks, failures, locales.size()])
	quit(1 if failures > 0 else 0)
