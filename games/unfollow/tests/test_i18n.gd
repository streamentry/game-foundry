extends SceneTree
## In-game translations: every shipped locale translates every string, keeps its
## placeholders, and fits the fixed HUD/button sizes after shrink-to-fit.
const DT := 1.0 / 60.0
const MIN_SCALE := 0.6
var failures := 0
var tight: Array[String] = []

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("run_checks")

func source_keys() -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	return data.keys()

func placeholders(text: String) -> Array:
	var rx := RegEx.create_from_string("%0?\\d*[ds]")
	return rx.search_all(text).map(func(m): return m.get_string())

func table_checks(keys: Array) -> Array:
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	check(paths.size() >= 61, "at least 60 languages besides English (%d locales)" % paths.size())
	var locales := []
	for path in paths:
		var t := load(path) as Translation
		check(t != null, "translation loads: %s" % path)
		if t == null:
			continue
		locales.append(t.locale)
		for key in keys:
			var value := String(t.get_message(key))
			check(not value.is_empty(), "%s translates %s" % [t.locale, key])
			check(placeholders(value) == placeholders(key), "%s keeps placeholders in %s" % [t.locale, key])
			check(value.count("\n") == key.count("\n"), "%s keeps line breaks in %s" % [t.locale, key])
	return locales

func fit_checks(locales: Array) -> void:
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	for loc in locales:
		TranslationServer.set_locale(loc)
		# Visit every text state: start, walking with followers, recovery, pause, end.
		game.restart()
		game.update_ui()
		measure(game, loc)
		game.begin_walk()
		game.model.add_npc(game.model.player)
		for i in 45:
			game._physics_process(DT)
		game.update_ui()
		measure(game, loc)
		game.release_group()
		game.update_ui()
		measure(game, loc)
		game.toggle_pause()
		game.update_ui()
		measure(game, loc)
		game.toggle_pause()
		game.finish_walk()
		game.update_ui()
		measure(game, loc)
	TranslationServer.set_locale("en")
	game.queue_free()
	await process_frame

func measure(game, loc: String) -> void:
	for control in game.fitted:
		if not control.is_visible_in_tree():
			continue
		var shown: String = control.atr(control.text)
		var base: int = game.fitted[control].base
		var font_size: int = control.get_theme_font_size("font_size")
		var room: float = game.fitted[control].width - (40.0 if control is Button else 4.0)
		check(is_equal_approx(control.size.x, game.fitted[control].width), "%s keeps the designed width of %s" % [loc, control.text])
		var font: Font = control.get_theme_font("font")
		var width: float = game.widest_line(font, shown, font_size)
		check(width <= room + 0.5, "%s fits %s (%.0f > %.0f px at %d px)" % [loc, shown.replace("\n", " / "), width, room, font_size])
		if font_size <= int(base * MIN_SCALE) + 1:
			tight.append("%s: %s" % [loc, shown.replace("\n", " / ")])

func guard_checks() -> void:
	# The startup font check: real text passes, a letter no font has fails.
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	var font := load("res://theme/system_sans.tres") as Font
	check(game.renders(font, "Let go · Walk again"), "font check passes English")
	check(not game.renders(font, String.chr(0x10FFFD)), "font check fails a letter no font has")
	# Device fonts are attached explicitly for the player's script (macOS here).
	# Only where the machine has a Thai font (the Linux CI image may not).
	# Linux can name a font for Thai that has no Thai letters, so load and look.
	var has_thai := false
	for path in OS.get_system_font_path_for_text("sans-serif", "ป"):
		var probe := FontFile.new()
		if not path.get_file().begins_with("LastResort") and probe.load_dynamic_font(path) == OK:
			for face in probe.get_face_count():
				var font_face := FontFile.new()
				font_face.load_dynamic_font(path)
				font_face.set_face_index(0, face)
				has_thai = has_thai or font_face.has_char(0x0E1B)
	if has_thai:
		var thai: Array = game.device_fonts_for(font, [] as Array[Font], "ปล่อยไป")
		check(not thai.is_empty() and thai.all(func(f): return f is FontFile), "Thai text gets an explicit device font")
	TranslationServer.set_locale("ja")
	check(not game.translated_sample().is_empty(), "sample comes from the active translation")
	# Bundled Chinese fonts cover every character of their translation (rerun
	# tools/make_cjk_fonts.py after changing the Chinese text).
	for pair in [["zh_Hans", "res://theme/fonts/NotoSansSC-UNFOLLOW.ttf"], ["zh_Hant", "res://theme/fonts/NotoSansTC-UNFOLLOW.ttf"]]:
		TranslationServer.set_locale(pair[0])
		var bundled := load(pair[1]) as Font
		var sample: String = game.translated_sample()
		var missing := ""
		for i in sample.length():
			var c := sample.unicode_at(i)
			if c > 0x20 and not bundled.has_char(c):
				missing += String.chr(c)
		check(not sample.is_empty() and missing.is_empty(), "%s bundled font covers its text (missing: %s)" % [pair[0], missing])
	TranslationServer.set_locale("en")
	game.queue_free()
	await process_frame

func run_checks() -> void:
	await guard_checks()
	var keys := source_keys()
	var locales := table_checks(keys)
	await fit_checks(locales)
	for line in tight:
		print("UNFOLLOW i18n near minimum size: ", line)
	print("UNFOLLOW i18n locales: ", locales.size(), " failures: ", failures)
	quit(1 if failures else 0)
