extends SceneTree
## The play screen fits one screen with no scrolling at 375 x 667 and 414 x 896 (App Review rejected
## 1.1.0 under guideline 4: controls cut off on a small window). For the first board, a board in
## progress, a selected piece (Turn back and Flip shown) and a finished figure, in English and in
## German (long words), every visible key and label lies inside the screen, the card keeps at least
## 60 % of the width, and the card keeps its size when the figure is finished.
const Display = preload("res://scripts/kit/display.gd")
const SAVE := "user://playtest_v1.json"
const SCREENS := [Vector2i(375, 667), Vector2i(414, 896)]
const MODES := ["launch", "mid", "turn", "win"]
const LANGS := ["en", "de"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fits watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Display.clear_saved()


func _settle(n: int = 6) -> void:
	for i in n:
		await process_frame


func _resize(screen: Vector2i) -> void:
	for c in root.size_changed.get_connections():
		root.size_changed.disconnect(c["callable"])
	root.size = screen


func _check(scene: Node, label: String) -> void:
	var rect := scene.get_viewport().get_visible_rect()
	var out: Array[String] = []
	for node in scene.page.find_children("*", "Control", true, false):
		if not (node is Label or node is BaseButton):
			continue
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if r.end.y > rect.size.y + 1.0 or r.end.x > rect.size.x + 1.0 or r.position.x < -1.0:
			out.append("%s \"%s\" ends at (%d, %d)" % [c.get_class(), str(c.get("text")).left(20), int(r.end.x), int(r.end.y)])
	expect(out.is_empty(), "%s: everything on one screen: %s" % [label, ", ".join(out.slice(0, 4))])
	var board: Control = scene.board
	expect(board.card >= board.width * 0.6 - 0.5, "%s: the card keeps 60%% of the width (%d of %d)" % [label, int(board.card), int(board.width)])


func _run() -> void:
	for screen in SCREENS:
		_resize(screen)
		for lang in LANGS:
			var cards := {}
			for mode in MODES:
				_clean()
				var scene: Node = load("res://scenes/main.tscn").instantiate()
				root.add_child(scene)
				await _settle()
				if mode != "launch" or lang != "en":
					scene.qa_mode(mode if lang == "en" else "%s@%s" % [mode, lang])
				await _settle(8)
				var label := "%dx%d %s %s" % [screen.x, screen.y, lang, mode]
				_check(scene, label)
				cards[mode] = (scene.board as Control).card
				scene.queue_free()
				await _settle(2)
			expect(absf(float(cards["win"]) - float(cards["mid"])) < 1.0 or absf(float(cards["win"]) - float(cards["launch"])) < 1.0,
				"%dx%d %s: the card keeps its size when the figure is finished (%s)" % [screen.x, screen.y, lang, str(cards)])
	_clean()
	print("fits screen checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
