extends SceneTree
## Every shipped language on the real scene: complete tables with the same placeholders in the same
## order, a font for every letter, and no text past its box or the screen on the play screen and
## each sheet at 375x667 (Larger text off and on). Vietnamese is not shipped.
## Prints checks=N failures=M.

const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
## Words that are the same in some languages.
const SAME_OK := ["Notes", "Pear", "Cherry", "Panel %d", "Help", "Settings", "Hint", "Next", "Sound", "Vibration", "Score %d", "Best %d", "Close", "Language"]
## Scripts no bundled font draws: a system without a font for them shows English instead.
const DEVICE_ONLY := ["ar", "he", "hi", "th", "ja", "ko"]
const SCREENS := ["bench", "picked", "notes", "wrong", "hint", "done", "help", "why", "settings", "shelf"]
var checks := 0
var failures := 0
var reported := {}
var rx := RegEx.create_from_string("%[ds]")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		push_error("locale gate watchdog")
		quit(1))
	call_deferred("_run")


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _table(code: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/%s.json" % code))


func _tables(codes: Array) -> void:
	var english := _table("en")
	expect(codes.size() == 36, "36 languages (%d)" % codes.size())
	expect(not codes.has("vi"), "no Vietnamese")
	for code in codes:
		var t := _table(code)
		expect(t.size() == english.size(), "%s has every string (%d of %d)" % [code, t.size(), english.size()])
		var same := 0
		for key in english:
			var v := String(t.get(key, ""))
			expect(v != "", "%s translates: %s" % [code, key])
			expect(_marks(v) == _marks(key), "%s keeps placeholders in order: %s" % [code, key])
			expect(v.count("{context}") == String(key).count("{context}"), "%s keeps the state once: %s" % [code, key])
			if code != "en" and v == key and not key in SAME_OK:
				same += 1
		expect(same <= 2, "%s leaves %d strings in English" % [code, same])
	# A new string in code must reach the table, or it would show in English everywhere.
	var lit := RegEx.create_from_string("(?:I18n\\.t\\(|status = |key_button\\(|sign_button\\(\"[a-z]+\", )\"([^\"]+)\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for m in lit.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				var text := m.get_string(1).c_unescape()
				expect(english.has(text), "%s: not in the language table: %s" % [file, text])
	for wood in preload("res://scripts/shelf.gd").WOODS:
		expect(english.has(wood), "a wood is in the table: %s" % wood)


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Text drawn wider or taller than the box it was given, or a control past the screen.
func _misfits(app: Node) -> Array[String]:
	var out: Array[String] = []
	var screen := Rect2(Vector2.ZERO, app.get_viewport().get_visible_rect().size)
	var holder: Node = app.sheets if app.sheets.is_open() else app.frame
	for node in holder.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or not (c is Label or c is BaseButton):
			continue
		var text := str(c.get("text"))
		if text == "":
			continue
		var rect := c.get_global_rect()
		var scrolls := false
		var up := c.get_parent()
		while up != null:
			scrolls = scrolls or up is ScrollContainer
			up = up.get_parent()
		if rect.end.x > screen.end.x + 1.0 or rect.position.x < -1.0 or (not scrolls and rect.end.y > screen.end.y + 1.0):
			out.append("off screen: %s" % text.left(30))
		if c is Label:
			var l := c as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var font := l.get_theme_font("font")
				var px := l.get_theme_font_size("font_size")
				if font.get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x + 2.0:
					out.append("cut short: %s (%d in %d)" % [text, int(font.get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x), int(l.size.x)])
		elif c is Button and not c is OptionButton:
			if c.get_combined_minimum_size().x > c.size.x + 1.0:
				out.append("button too narrow: %s" % text.left(30))
		var word := _broken_word(c, text)
		if word != "":
			out.append("word broken across lines: %s" % word)
	return out


## A word wider than the box that wraps it would be cut in the middle. Chinese, Japanese and Thai
## may break between any letters.
func _broken_word(c: Control, text: String) -> String:
	var locale := TranslationServer.get_locale()
	if locale.begins_with("zh") or locale.begins_with("ja") or locale.begins_with("th"):
		return ""
	var wraps: bool = (c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF) \
		or (c is Button and (c as Button).autowrap_mode != TextServer.AUTOWRAP_OFF)
	if not wraps or c is CheckButton:
		return ""
	var room := c.size.x
	if c is Button:
		var box := c.get_theme_stylebox("normal")
		room -= box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	var font := c.get_theme_font("font")
	var px := c.get_theme_font_size("font_size")
	for part in tr(text).replace("\n", " ").split(" ", false):
		if font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room + 1.0:
			return part
	return ""


func _show(app: Node, state: String) -> void:
	app.sheets.close()
	app._forget_hint()
	app.status = ""
	app.writing_notes = false
	app.chosen = -1
	app._lay("5-7", false)
	var b = app.bench
	match state:
		"picked":
			app.data["finished"] = 0
			app.on_square(b.values.find(0))
		"notes":
			app.on_notes()
		"wrong":
			for i in b.values.size():
				if b.values[i] == 0 and b.panel["touch"][i].any(func(j: int) -> bool: return b.values[j] > 0 and b.values[j] <= b.panel["sizes"][i]):
					app.chosen = i
					app.on_digit(b.values[b.panel["touch"][i].filter(func(j: int) -> bool: return b.values[j] > 0 and b.values[j] <= b.panel["sizes"][i])[0]])
					break
		"hint":
			app.on_hint()
		"done":
			b.values = b.panel["solution"].duplicate()
		"help":
			app.on_help()
		"why":
			app._lay("4-29", false)
			for k in 30:
				var step: Dictionary = app.bench.hint()
				if step["before"].size() > 1:
					break
				app.bench.put(step["cell"], step["digit"])
			app.on_hint()
			app.on_help()
		"settings":
			app.sheets.settings()
		"shelf":
			app.sheets.shelf(3)
	app.refresh()


func _run() -> void:
	var codes: Array = I18n.LANGS.map(func(p: Array) -> String: return p[0])
	_tables(codes)
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.instant = true
	app.save_path = "user://locale_test.json"
	root.add_child(app)
	await _settle(6)
	var fell_back: Array[String] = []
	for code in codes:
		app.data["lang"] = code
		app.rebuild()
		await _settle(3)
		var shown := TranslationServer.get_locale()
		if shown != code and not shown.begins_with(code):
			fell_back.append(code)
			expect(code in DEVICE_ONLY, "%s cannot be drawn here but should be: showing %s" % [code, shown])
			continue
		for large in [false, true]:
			Display.set_large_text(large)
			Display.apply(app)
			for state in SCREENS:
				_show(app, state)
				await _settle(3)
				var bad := _misfits(app)
				expect(bad.is_empty(), "%s %s%s: %s" % [code, state, " large" if large else "", ", ".join(bad.slice(0, 3))])
			app.sheets.close()
		Display.set_large_text(false)
	print("shown in English for lack of a font: %s" % str(fell_back))
	app.queue_free()
	await _settle(2)
	Display.clear_saved()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://locale_test.json"))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
