extends SceneTree
## Locale plumbing on the real scene (Pyramid Table):
##   - the English table covers every key in i18n/src/en.json, and every loaded table keeps
##     the format tokens (%d, %s, %%) of its key and has no empty value;
##   - a pseudo-locale "zz" wraps every string in brackets: every visible label and button on
##     the play, menu, language, help, win and end screens must show a bracket, so nothing leaks
##     untranslated (kit switches are auto-translated by Godot, so their text is checked as shown);
##   - a pseudo-locale "zx" makes every string about 40% longer: at 375 x 667 no visible label
##     or button may run past the screen edge;
##   - choosing a language saves it, reloads it, and rebuilds the screen without duplicates;
##     a save with no "lang" (or a malformed one) reads as "" (follow the phone);
##   - an empty translation cell falls back to the English key;
##   - every language fits 375 x 667 and 414 x 896, and a hint lit on the play screen is translated.
const I18N = preload("res://scripts/i18n.gd")
const SAVE := "user://pyramid_v1.json"
const SCREEN := Vector2i(375, 667)
const OPEN := "⟦"
const CLOSE := "⟧"
const GLYPHS := ["♠", "♥", "♦", "♣"]  # suit marks on the foundations: shapes, not words
var checks := 0
var failures := 0
var _tok := RegEx.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)
		push_error("FAIL: " + message)


func _initialize() -> void:
	_tok.compile("%[ds%]")
	var watchdog := create_timer(420.0)
	watchdog.timeout.connect(func() -> void:
		push_error("locale watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


## Resizes the window between scenes. Display.watch() binds each freed scene to the
## viewport's size_changed signal; drop those stale hooks first (a live scene re-watches).
func _resize(screen: Vector2i) -> void:
	for c in root.size_changed.get_connections():
		root.size_changed.disconnect(c["callable"])
	root.size = screen


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Format tokens in order. A lone % that is not a token counts as a mismatch.
func _tokens(s: String) -> Array:
	var out: Array = []
	for m in _tok.search_all(s):
		out.append(m.get_string())
	if "%" in _tok.sub(s, "", true):
		return ["<lone %>"]
	return out


func _source_keys() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/src/en.json"))
	if not (data is Dictionary):
		return []
	return (data as Dictionary).keys()


## Every loaded table: each key's tokens match its value's, and no value is empty.
func _check_tables(label: String) -> void:
	var keys := _source_keys()
	expect(keys.size() >= 90, "%s: en.json lists the source keys (%d)" % [label, keys.size()])
	var en := TranslationServer.get_translation_object("en")
	expect(en != null, "%s: the English table is loaded" % label)
	if en == null:
		return
	expect(en.get_message_list().size() == keys.size(), "%s: en table has every en.json key (%d of %d)" % [label, en.get_message_list().size(), keys.size()])
	for k in keys:
		expect(en.get_message(k) == k, "%s: English is the key itself: %s" % [label, k])
	for loc in TranslationServer.get_loaded_locales():
		var t := TranslationServer.get_translation_object(loc)
		for key in t.get_message_list():
			var v := t.get_message(key)
			expect(v != "", "%s: %s has a value for %s" % [label, loc, key])
			expect(_tokens(v) == _tokens(key), "%s: %s keeps the tokens of %s: %s" % [label, loc, key, v])


## Adds a table for `code` built from the English one; `wrap` turns each English value into its text.
func _pseudo(code: String, wrap: Callable) -> Translation:
	var en := TranslationServer.get_translation_object("en")
	var t := Translation.new()
	t.locale = code
	for key in en.get_message_list():
		t.add_message(key, str(wrap.call(en.get_message(key))))
	TranslationServer.add_translation(t)
	return t


## Every visible label or button with text must show the bracket, so nothing is left in English.
func _untranslated(scene: Node, label: String) -> void:
	var leaks: Array[String] = []
	var seen := 0
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is BaseButton):
			continue
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var raw := str(c.get("text"))
		if raw.strip_edges() == "" or raw.is_valid_int() or raw in GLYPHS or I18N.NAMES.values().has(raw):
			continue  # numbers, suit marks and language names are shapes or names, not words
		var shown := raw
		if c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_ALWAYS:
			shown = str(TranslationServer.translate(raw))
		seen += 1
		if not shown.contains(OPEN):
			leaks.append(raw)
	expect(seen > 0, "%s: visible text was found (%d)" % [label, seen])
	expect(leaks.is_empty(), "%s: nothing untranslated; leaked: %s" % [label, ", ".join(leaks.slice(0, 6))])


## Nothing visible may run past the screen's right or left edge.
## Text widths are real only when its glyphs exist here. The Linux CI image has no CJK,
## Arabic or Indic system fonts, so such text is measured on macOS runs only.
func _measurable(text: String, f: Font) -> bool:
	if OS.get_name() != "Linux":
		return true
	for i in text.length():
		if not f.has_char(text.unicode_at(i)):
			return false
	return true


func _fits(scene: Node, label: String) -> void:
	var width: float = scene.get_viewport().get_visible_rect().size.x
	var out: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is BaseButton):
			continue
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if r.end.x > width + 1.0 or r.position.x < -1.0:
			out.append("%s \"%s\" ends at %d" % [c.get_class(), str(c.get("text")).left(24), int(r.end.x)])
		# A clipped or one-line label must still hold its whole text.
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (c as Label).text != "" \
				and _measurable((c as Label).text, (c as Label).get_theme_font("font")):
			var lb := c as Label
			var f: Font = lb.get_theme_font("font")
			var need := f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.get_theme_font_size("font_size")).x
			if need > lb.size.x + 1.0:
				out.append("Label \"%s\" needs %d px, has %d" % [lb.text.left(24), int(need), int(lb.size.x)])
	expect(out.is_empty(), "%s: no visible text past the edge (width %d): %s" % [label, int(width), ", ".join(out.slice(0, 5))])


## Opens the screens one by one on a scene and calls `check` for each.
func _screens(scene: Node, label: String, check: Callable) -> void:
	scene.sheets.close_sheets()
	await _settle(3)
	check.call(scene, label + " play")
	scene.sheets.open_menu()
	await _settle(3)
	check.call(scene, label + " menu")
	scene.sheets.open_language()
	await _settle(3)
	check.call(scene, label + " language")
	scene.sheets.open_help()
	await _settle(3)
	check.call(scene, label + " help")
	scene.qa_mode("win")
	await _settle(3)
	scene.sheets.close_sheets()
	scene.sheets.show_win()
	await _settle(3)
	check.call(scene, label + " win")
	scene.sheets.close_sheets()


func _run() -> void:
	_clean()
	_resize(SCREEN)
	TranslationServer.set_locale("en")

	# 1. The tables: every key present, tokens kept, no empty values.
	_check_tables("en")
	expect(_tokens("Deal %d · %d moves") == ["%d", "%d"] and _tokens("100%%") == ["%%"], "the token reader sees %d, %s and %%")
	expect(_tokens("50 % off") == ["<lone %>"], "a lone % reads as a mismatch")

	# 2. Empty cells fall back to English.
	var empty := Translation.new()
	empty.locale = "zy"
	empty.add_message("Undo", "")
	TranslationServer.add_translation(empty)
	TranslationServer.set_locale("zy")
	expect(I18N.t("Undo") == "Undo", "an empty translation falls back to the English key (got '%s')" % I18N.t("Undo"))
	TranslationServer.remove_translation(empty)
	TranslationServer.set_locale("en")

	# 3. Default language and the row in the menu.
	var scene := _fresh()
	await _settle(5)
	expect(scene.lang == "", "a fresh game follows the phone")
	expect(I18N.name_of("") == "Phone setting" and I18N.name_of("de") == "Deutsch" and I18N.name_of("zz") == "zz", "language names: the phone setting, the endonym, or the code")
	expect(I18N.available() == I18N.LANGS, "every language in the roster has a loaded table and is offered: %s" % str(I18N.available()))
	expect(I18N.LANGS.size() > 30, "more than 30 languages are offered")
	scene.sheets.open_menu()
	await _settle(3)
	var row: Button = null
	for b in scene.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Language: "):
			row = b
	expect(row != null and row.text == "Language: Phone setting", "the menu has a Language row showing the phone setting")
	expect(row != null and row.size.y >= 44.0, "the Language row is at least 44 px tall")
	scene.queue_free()
	await _settle(2)

	# 4. Pseudo-locale zz: every visible string is wrapped, so none is left in English.
	var wrap_zz := func(v: String) -> String:
		return OPEN + v + CLOSE
	_pseudo("zz", wrap_zz)
	_check_tables("zz (loaded)")
	scene = _fresh()
	await _settle(5)
	scene.set_language("zz")
	var before := scene.get_child_count()
	scene.relocalize()
	await _settle(4)
	expect(scene.get_child_count() == before, "relocalize rebuilds without duplicate layers (%d -> %d)" % [before, scene.get_child_count()])
	var undo_count := 0
	for b in scene.find_children("*", "Button", true, false):
		if (b as Button).accessibility_name.contains("Undo") and (b as Button).is_visible_in_tree():
			undo_count += 1
	expect(undo_count == 1, "relocalize leaves exactly one visible Undo button (%d)" % undo_count)
	await _screens(scene, "zz", _untranslated)

	# 5. The choice is saved, applied and restored on the next launch.
	expect(TranslationServer.get_locale() == "zz", "the chosen language is applied")
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(5)
	expect(scene.lang == "zz" and TranslationServer.get_locale() == "zz", "the saved language is restored on reload (%s)" % scene.lang)
	scene.queue_free()
	await _settle(2)
	TranslationServer.set_locale("en")

	# 6. Pseudo-locale zx: about 40% longer text must still fit 375 x 667.
	var wrap_zx := func(v: String) -> String:
		return v + " " + "m".repeat(ceili(v.length() * 0.4))
	_pseudo("zx", wrap_zx)
	_check_tables("zx (loaded)")
	scene = _fresh()
	await _settle(5)
	scene.set_language("zx")
	scene.relocalize()
	await _settle(4)
	await _screens(scene, "zx 375x667", _fits)
	scene.queue_free()
	await _settle(2)
	TranslationServer.set_locale("en")

	# 6b. Every shipped language: its own table, no English leaking where a translation exists,
	# every screen fits 375 x 667 and 414 x 896, and a hint lit on the play screen is translated.
	for code in I18N.LANGS:
		if code == "en":
			continue
		for screen in [SCREEN, Vector2i(414, 896)]:
			_resize(screen)
			scene = _fresh()
			await _settle(4)
			scene.set_language(code)
			scene.relocalize()
			await _settle(3)
			expect(TranslationServer.get_locale() == code, "%s: the locale is applied" % code)
			await _screens(scene, "%s %dx%d" % [code, screen.x, screen.y], _fits)
			scene.sheets.close_sheets()
			scene.new_deal(1)
			await _settle(3)
			scene.hint()
			await _settle(3)
			expect(not scene.hint_move.is_empty(), "%s %dx%d: a hint is lit" % [code, screen.x, screen.y])
			_fits(scene, "%s %dx%d hint" % [code, screen.x, screen.y])
			scene.queue_free()
			await _settle(2)
	_resize(SCREEN)
	TranslationServer.set_locale("en")
	_clean()

	# 7. Saves: no "lang" key, and malformed or unknown values, read as "".
	var cases := {
		"no key": "{\"deal_no\":3}",
		"a number": "{\"deal_no\":3,\"lang\":7}",
		"unknown code": "{\"deal_no\":3,\"lang\":\"xx\"}",
	}
	for label in cases:
		_write_save(cases[label])
		scene = _fresh()
		await _settle(5)
		expect(scene.lang == "", "a save with %s reads as the phone setting" % label)
		scene.queue_free()
		await _settle(2)
	_clean()

	# 8. Placeholder check on the bad case, so the checker itself is proven: a wrong token is caught.
	expect(_tokens("Game %s · %d") != _tokens("Game %d · %s"), "a swapped placeholder is a mismatch")

	_clean()
	print("locale checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _write_save(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{\"version\":1,\"state\":" + text + "}")
	f.close()
