extends SceneTree
## Every character on every screen comes from a bundled font. An iPhone fills nothing in: on the
## iOS simulator (2026-12-26) Canasta Table showed cards without suits, while a Mac drew them
## from a system font, so no other test could see it. Flower cards draw their own text, so the
## script text is checked as well as the labels.
const FONTS := ["res://fonts/Fraunces-Variable.ttf", "res://fonts/Manrope-Variable.ttf"]
const SAVE := "user://playtest_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: symbols watchdog")
		quit(1))
	call_deferred("_run")


func _bundled(font: Font, code: int) -> bool:
	if font is FontVariation:
		font = (font as FontVariation).base_font
	return font != null and font.resource_path in FONTS and font.has_char(code)


func _scripts(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts(dir.path_join(d), out)


func _look(scene: Node, mode: String) -> void:
	var missing := {}
	var seen := 0
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is Button) or not (node as Control).is_visible_in_tree():
			continue
		var text := str(node.get("text"))
		var font: Font = (node as Control).get_theme_font("font")
		for i in text.length():
			var c := text.unicode_at(i)
			if c <= 0x20:
				continue
			seen += 1
			if not _bundled(font, c):
				missing[String.chr(c)] = text.left(30)
	expect(seen > 20 and missing.is_empty(), "%s: a bundled font has every character (missing: %s)" % [mode, missing])


func _run() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.motion.reduced_motion = true
	for i in 5:
		await process_frame
	expect(not _bundled(scene.f_ui, "♠".unicode_at(0)), "the check itself notices a missing symbol")
	_look(scene, "launch")
	for mode in ["mid", "koikoi", "win", "menu"]:
		scene.qa_mode(mode)
		for i in 3:
			await process_frame
		_look(scene, mode)
	var files: Array = []
	_scripts("res://scripts", files)
	expect(files.size() > 10, "the scripts are found (%d)" % files.size())
	for path in files:
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for n in lines.size():
			if lines[n].strip_edges().begins_with("#"):
				continue
			# A validator's ban list of emoji (scripts/foundry/nudge_scheduler.gd): searched for, never shown.
			if lines[n].strip_edges().begins_with("const BANNED_EMOJI"):
				continue
			for i in lines[n].length():
				var c := lines[n].unicode_at(i)
				if c > 0x7E:
					expect(FONTS.all(func(f: String) -> bool: return (load(f) as Font).has_char(c)),
						"%s:%d prints %s, which a bundled font lacks" % [path, n + 1, String.chr(c)])
	scene.queue_free()
	await process_frame
	print("symbols checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
