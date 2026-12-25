extends SceneTree
## Every character on every screen comes from a bundled font. An iPhone has no fallback for
## the suit symbols: on the iOS simulator (2026-12-26) 1.1.0 showed cards without suits,
## while a Mac drew them from a system font, so no other test could see it.
## The card draws its suits as shapes, so its code must not print them as text either.
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: symbols watchdog")
		quit(1))
	call_deferred("_run")


func _bundled(font: Font, code: int) -> bool:
	if font is FontVariation:
		font = (font as FontVariation).base_font
	return font != null and font.has_char(code)


func _run() -> void:
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	expect(not _bundled(scene.f_num, "♠".unicode_at(0)), "the check itself notices a missing symbol")
	for mode in ["launch", "table", "help", "menu", "out", "foot", "foot_ready", "foot_help", "foot_menu", "foot_out"]:
		scene.qa_mode(mode)
		for i in 3:
			await process_frame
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
	for path in ["res://scripts/kit/card_face.gd", "res://scripts/canasta_card.gd", "res://scripts/board.gd", "res://scripts/sheets.gd", "res://scripts/main.gd"]:
		var code := FileAccess.get_file_as_string(path)
		for s in ["♠", "♥", "♦", "♣"]:
			expect(not code.contains(s), "%s prints no %s" % [path, s])
	scene.queue_free()
	await process_frame
	print("symbols checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
