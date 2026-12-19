extends SceneTree
## Locale plumbing on the real scene (Tangram Atelier):
##   - the English table covers every key in i18n/src/en.json, every key is in i18n/strings.csv, and every
##     loaded table keeps the format tokens (%d, %s, %%) of its key and has no empty value;
##   - a pseudo-locale "zz" wraps every string in brackets: every visible label and button on the play,
##     mid, menu, language, help, chapters and win screens must show a bracket, so nothing leaks in English
##     (the product name, numbers and punctuation aside);
##   - a pseudo-locale "zx" makes every string about 40% longer: at 375 x 667 no visible label or button
##     may run past the screen edge, with Larger text off and on;
##   - choosing a language saves it, reloads it and redraws the screen without duplicates; a save with no
##     "lang" (or a malformed one) reads as "" (follow the phone); a saved language survives a relaunch;
##   - an empty translation cell falls back to the English key;
##   - the picker offers only languages that have translated text;
##   - every language with text fits 375 x 667 and 414 x 896, with Larger text off and on, and a hint is
##     explained in it;
##   - a right-to-left language does not mirror the board.
const I18N = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")
const SAVE := "user://playtest_v1.json"
const SCREEN := Vector2i(375, 667)
const OPEN := "⟦"
const CLOSE := "⟧"
const TITLE := "Tangram Atelier"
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
	var watchdog := create_timer(600.0)
	watchdog.timeout.connect(func() -> void:
		push_error("locale watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Display.clear_saved()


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


## Every loaded table: each key's tokens match its value's (an empty cell is English, so it is skipped).
## Tables are read key by key: an imported CSV table does not list its messages.
func _check_tables(label: String) -> void:
	var keys := _source_keys()
	expect(keys.size() >= 100, "%s: en.json lists the source keys (%d)" % [label, keys.size()])
	var en := TranslationServer.get_translation_object("en")
	expect(en != null, "%s: the English table is loaded" % label)
	if en == null:
		return
	for k in keys:
		expect(en.get_message(k) == k, "%s: English is the key itself: %s" % [label, k])
	for loc in TranslationServer.get_loaded_locales():
		var t := TranslationServer.get_translation_object(loc)
		for k in keys:
			var v := str(t.get_message(k))
			if v == "":
				continue
			expect(_tokens(v) == _tokens(str(k)), "%s: %s keeps the tokens of %s: %s" % [label, loc, k, v])


## Every key of en.json is a row of i18n/strings.csv (the file the translation tables are built from).
func _check_csv() -> void:
	var csv := FileAccess.get_file_as_string("res://i18n/strings.csv")
	expect(csv.begins_with("keys,en,"), "strings.csv starts with the keys and English columns")
	for key in _source_keys():
		var row: String = "\n" + str(key) + ","
		var quoted: String = "\n\"" + str(key).replace("\"", "\"\"") + "\","
		expect(csv.contains(row) or csv.contains(quoted), "strings.csv has the row for %s" % key)


## Adds a table for `code` built from the English one; `wrap` turns each English value into its text.
func _pseudo(code: String, wrap: Callable) -> Translation:
	var en := TranslationServer.get_translation_object("en")
	var t := Translation.new()
	t.locale = code
	for key in _source_keys():
		t.add_message(str(key), str(wrap.call(en.get_message(str(key)))))
	TranslationServer.add_translation(t)
	return t


func _has_letters(s: String) -> bool:
	for i in s.length():
		var c := s.substr(i, 1)
		if c.to_lower() != c.to_upper():
			return true
	return false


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
		if raw.strip_edges() == "" or raw == TITLE or not _has_letters(raw) or I18N.NAMES.values().has(raw):
			continue  # numbers, the product name, punctuation, the "?" mark and language names are not words
		var shown := raw
		if c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_ALWAYS:
			shown = str(TranslationServer.translate(raw))
		seen += 1
		if not shown.contains(OPEN):
			leaks.append(raw)
	expect(seen > 0, "%s: visible text was found (%d)" % [label, seen])
	expect(leaks.is_empty(), "%s: nothing untranslated; leaked: %s" % [label, ", ".join(leaks.slice(0, 6))])


## Nothing visible may run past the screen's right or left edge, and no one-line label may cut its text.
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
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (c as Label).text != "":
			var lb := c as Label
			var f: Font = lb.get_theme_font("font")
			var need := f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.get_theme_font_size("font_size")).x
			if need > lb.size.x + 1.0:
				out.append("Label \"%s\" needs %d px, has %d" % [lb.text.left(24), int(need), int(lb.size.x)])
	expect(out.is_empty(), "%s: no visible text past the edge (width %d): %s" % [label, int(width), ", ".join(out.slice(0, 5))])


## Opens the screens one by one on a scene and calls `check` for each: the play screen, the mid-figure
## play screen, the menu, the language picker, the help sheet, the chapters and the win card.
func _screens(scene: Node, label: String, check: Callable) -> void:
	scene.sheets.close()
	await _settle(3)
	check.call(scene, label + " play")
	scene.qa_mode("mid")
	await _settle(3)
	check.call(scene, label + " mid")
	scene.sheets.open_menu()
	await _settle(3)
	check.call(scene, label + " menu")
	scene.sheets.open_language()
	await _settle(3)
	check.call(scene, label + " language")
	scene.sheets.open_help()
	await _settle(3)
	check.call(scene, label + " help")
	scene.sheets.open_chapters()
	await _settle(3)
	check.call(scene, label + " chapters")
	scene.sheets.close()
	scene.qa_mode("win")
	await _settle(3)
	check.call(scene, label + " win")
	scene.sheets.close()


func _find_button(scene: Node, prefix: String) -> Button:
	var found: Button = null
	for b in scene.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(prefix) and (b as Button).is_visible_in_tree():
			found = b
	return found


func _run() -> void:
	_clean()
	_resize(SCREEN)
	TranslationServer.set_locale("en")

	# 1. The tables: every key present, in the CSV, tokens kept, no empty values.
	_check_tables("en")
	_check_csv()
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

	# 3. Default language, the picker and the row in the menu.
	var scene := _fresh()
	await _settle(5)
	expect(scene.lang == "", "a fresh game follows the phone")
	expect(I18N.name_of("") == "Phone setting" and I18N.name_of("de") == "Deutsch" and I18N.name_of("zz") == "zz", "language names: the phone setting, the endonym, or the code")
	expect(I18N.LANGS.size() > 30, "more than 30 languages are in the roster")
	expect(I18N.available().has("en"), "English is always offered")
	for code in I18N.available():
		expect(code == "en" or I18N._has_text(code), "%s is offered only with translated text" % code)
	scene.sheets.open_menu()
	await _settle(3)
	var row: Button = _find_button(scene, "Language: ")
	expect(row != null and row.text == "Language: Phone setting", "the menu has a Language row showing the phone setting")
	expect(row != null and row.size.y >= 44.0, "the Language row is at least 44 px tall")
	scene.sheets.open_language()
	await _settle(3)
	expect(_find_button(scene, "Phone setting") != null, "the picker lists the phone setting first")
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
	scene.qa_mode("hint")
	await _settle(3)
	scene.sheets.open_help()
	await _settle(2)
	expect(scene.hint_reason().begins_with(OPEN), "a hint is explained in the chosen language: %s" % scene.hint_reason())
	scene.sheets.close()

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

	# 6. Pseudo-locale zx: about 40% longer text must still fit 375 x 667, with Larger text off and on.
	var wrap_zx := func(v: String) -> String:
		return v + " " + "m".repeat(ceili(v.length() * 0.4))
	_pseudo("zx", wrap_zx)
	_check_tables("zx (loaded)")
	for large in [false, true]:
		Display.set_large_text(large)
		scene = _fresh()
		await _settle(5)
		scene.set_language("zx")
		scene.relocalize()
		await _settle(4)
		await _screens(scene, "zx 375x667 large=%s" % str(large), _fits)
		scene.queue_free()
		await _settle(2)
	Display.set_large_text(false)
	TranslationServer.set_locale("en")

	# 7. Every language with translated text: its screens fit 375 x 667 and 414 x 896, Larger text off and on.
	for code in I18N.available():
		if code == "en":
			continue
		for large in [false, true]:
			Display.set_large_text(large)
			for screen in [SCREEN, Vector2i(414, 896)]:
				_resize(screen)
				scene = _fresh()
				await _settle(4)
				scene.set_language(code)
				scene.relocalize()
				await _settle(3)
				expect(TranslationServer.get_locale() == code, "%s: the locale is applied" % code)
				await _screens(scene, "%s %dx%d large=%s" % [code, screen.x, screen.y, str(large)], _fits)
				scene.qa_mode("hint")
				await _settle(3)
				expect(scene.hint_slot >= 0, "%s %dx%d: a hint is lit" % [code, screen.x, screen.y])
				scene.queue_free()
				await _settle(2)
	Display.set_large_text(false)
	_resize(SCREEN)
	TranslationServer.set_locale("en")

	# 8. Right-to-left: the board keeps its place on the screen.
	scene = _fresh()
	await _settle(5)
	var board_x := (scene.board as Control).get_global_rect().position.x
	scene.set_language("ar")
	scene.relocalize()
	await _settle(4)
	expect(not (scene.board as Control).is_layout_rtl(), "the board is not mirrored in an Arabic layout")
	expect((scene.board as Control).get_global_rect().position.x == board_x, "the board keeps its place in Arabic (%s vs %s)" % [str((scene.board as Control).get_global_rect().position.x), str(board_x)])
	scene.queue_free()
	await _settle(2)
	TranslationServer.set_locale("en")

	# 9. Saves: a save with no "lang", or a malformed or unknown one, reads as "".
	var cases := {
		"no key": "{\"current\":3}",
		"a number": "{\"current\":3,\"lang\":7}",
		"unknown code": "{\"current\":3,\"lang\":\"xx\"}",
	}
	for label in cases:
		_write_save(cases[label])
		scene = _fresh()
		await _settle(5)
		expect(scene.lang == "", "a save with %s reads as the phone setting" % label)
		scene.queue_free()
		await _settle(2)
	_clean()

	# 10. Placeholder check on the bad case, so the checker itself is proven: a wrong token is caught.
	expect(_tokens("Game %s · %d") != _tokens("Game %d · %s"), "a swapped placeholder is a mismatch")

	_clean()
	TranslationServer.set_locale("en")
	print("locale checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _write_save(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{\"version\":1,\"state\":" + text + "}")
	f.close()
