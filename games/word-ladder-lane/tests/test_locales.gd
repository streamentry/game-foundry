extends SceneTree
## Every shipped language on the real scene: complete tables with the same placeholders, nothing left
## in English, no text past its box, no word broken inside a button, full targets, a font for every
## letter, and a ladder that stays left to right. Split over three files that run at the same time.
const Display = preload("res://scripts/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896)]
const SCREENS := ["launch", "choose", "hint", "back", "refuse", "solved", "help", "menu", "map", "language"]
## The same word in some languages, and names.
const SAME_OK := ["Menu", "Hint", "Undo", "Sound", "Vibration", "Support", "%d of %d", "START: %s", "Chapter %d of %d · %s", "%s: can you climb from %s to %s?"]
const NO_SPACES := ["ja", "ko", "th", "zh_Hans", "zh_Hant"]
const PARTS := 3
var part := 0
var checks := 0
var failures := 0
var english: Dictionary = {}
var marks := RegEx.create_from_string("%[ds]")
var reported := {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("FAIL: locale watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Display.clear_saved()
	for kit in ["daily", "milestones", "hint_log", "best_climbs"]:
		load("res://scripts/%s.gd" % kit).clear_all()


func _placeholders(text: String) -> Array:
	return marks.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _tables() -> void:
	expect(I18n.LANGS.size() > 30, "more than 30 languages (%d)" % I18n.LANGS.size())
	for pair in I18n.LANGS:
		var table := TranslationServer.get_translation_object(pair[0])
		expect(table != null and table.locale == pair[0], "%s has a table" % pair[0])
		if table == null:
			continue
		for key in english:
			var text := String(table.get_message(key))
			expect(text != "", "%s translates: %s" % [pair[0], key])
			expect(_placeholders(text) == _placeholders(key), "%s keeps the placeholders in order: %s" % [pair[0], key])


func _run() -> void:
	_clean()
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	if part == 0:
		_tables()
	root.size = SIZES[0]
	var app: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for i in 4:
		await process_frame
	app._set_reduced_motion(true, false)
	for index in I18n.LANGS.size():
		if index % PARTS != part:
			continue
		var loc: String = I18n.LANGS[index][0]
		app.choose_language(loc)
		await process_frame
		if OS.get_name() != "macOS" and TranslationServer.get_locale() == "en":
			continue   # no font for this script on a bare test machine: English by design
		expect(TranslationServer.get_locale() == loc, "the list switches to %s" % loc)
		for large in [false, true]:
			Display.set_large_text(large)
			for size: Vector2i in SIZES:
				root.size = size
				for screen: String in SCREENS:
					_show(app, screen)
					for i in 3:
						await process_frame
					_check(app, loc, "%s %dx%d%s %s" % [loc, size.x, size.y, " large" if large else "", screen])
					app.sheets.close()
	app.queue_free()
	await process_frame
	_clean()
	print("locales part %d checks=%d failures=%d" % [part, checks, failures])
	quit(1 if failures > 0 else 0)


func _show(app: Control, screen: String) -> void:
	app.coach_done = false
	match screen:
		"back":   # every rung used, the goal not reached, then Hint: the longest line there is
			app.qa_mode("full")
			app.state["path"] = _lost(app)
			app._refresh()
			app.hint()
		"refuse":
			app._qa_ladder(0, [])
			app.select(0)
			app.wheel.choose(23)
			app.climb()
		"launch":
			app._qa_ladder(0, [])
			app.coach_done = false
			app._say()
		_:
			if screen in ["choose", "solved"]:
				app._qa_ladder(0, [])
			app.qa_mode(screen)


## A climb that uses every rung of the ladder without reaching its goal.
func _lost(app: Control) -> Array:
	var Words := load("res://scripts/words.gd")
	var climbed: Array = []
	while climbed.size() < int(app.level["limit"]):
		var found := ""
		for i in 4:
			for c in "SMPTLBRCDNAEIOU":
				var now: String = app.Rules.current(app.level, climbed)
				var word := now.substr(0, i) + c + now.substr(i + 1)
				if found == "" and word != app.level["goal"] and Words.is_word(word) and app.Rules.check_step(app.level, climbed, word) == "":
					found = word
		if found == "":
			break
		climbed.append(found)
	return climbed


func _check(app: Control, loc: String, where: String) -> void:
	var window := root.get_visible_rect().size
	var points := root.size.x / window.x
	for node in app.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or not (c is Label or c is BaseButton or c is PanelContainer):
			continue
		var tag := "%s: \"%s\"" % [where, c.atr(str(c.get("text"))).left(40)]
		var box := c.get_global_rect()
		expect(box.position.x >= -1.0 and box.end.x <= window.x + 1.0, "%s stays on the screen (%d..%d of %d)" % [tag, box.position.x, box.end.x, window.x])
		if c is Label or c is BaseButton:
			expect(c.get_combined_minimum_size().x <= c.size.x + 1.0 and c.get_combined_minimum_size().y <= c.size.y + 1.0, "%s fits its box (%s in %s)" % [tag, c.get_combined_minimum_size(), c.size])
		if c is BaseButton and not c.disabled:
			expect(minf(box.size.x, box.size.y) * points >= 43.0, "%s is a full target (%.0f x %.0f pt)" % [tag, box.size.x * points, box.size.y * points])
		if (c is Label or c is Button) and c.text != "":
			_check_text(app, c, loc, tag)
	if not app.sheets.is_open():
		var status: Label = app.status_label
		expect(not status.visible or status.get_minimum_size().y <= status.size.y + 1.0, "%s: \"%s\" fits its two lines" % [where, status.text])
		var title: Label = app.heading
		var wide := title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
		expect(wide <= title.size.x + 1.0, "%s: the title is whole (%d of %d)" % [where, wide, title.size.x])
		for letter: Button in app.wheel._buttons:
			for tool: Button in [app.undo_button, app.hint_button, app.climb_button]:
				if letter.is_visible_in_tree():
					expect(not tool.get_global_rect().intersects(letter.get_global_rect().grow(-6.5)), "%s: '%s' leaves letter %s free" % [where, tool.text, letter.text])
		for i in 3:
			expect(app.ladder.tiles[i].global_position.x < app.ladder.tiles[i + 1].global_position.x, "%s: the word reads left to right" % where)


func _check_text(app: Control, c: Control, loc: String, tag: String) -> void:
	var text: String = c.atr(c.get("text"))
	var font := c.get_theme_font("font")
	if loc != "en":
		expect(not english.has(text) or text in SAME_OK or String(TranslationServer.translate(text)) == text, "%s is translated" % tag)
	if c is Button and not c is CheckButton and not loc in NO_SPACES and not app.wheel.is_ancestor_of(c):
		var face := c.get_theme_stylebox("normal")
		var room := c.size.x - face.get_margin(SIDE_LEFT) - face.get_margin(SIDE_RIGHT)
		for word in text.split(" ", false):
			var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			expect(wide <= room + 1.0, "%s: the word %s fits (%d of %d)" % [tag, word, wide, room])
	# A bare test machine has no fonts for the names of other languages; Chinese text itself is bundled.
	var own_name := I18n.LANGS.any(func(p: Array) -> bool: return text.ends_with(p[1]))
	if OS.get_name() == "macOS" or (loc.begins_with("zh") and not own_name):
		for i in text.length():
			var code := text.unicode_at(i)
			if code > 0x20 and not font.has_char(code) and not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(code)):
				expect(false, "%s: no font draws U+%04X" % [tag, code])
				return
