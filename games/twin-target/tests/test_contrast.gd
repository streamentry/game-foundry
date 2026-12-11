extends SceneTree

const SAVE := "user://twin_target_v1.cfg"

var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)


func _initialize() -> void:
	call_deferred("run")


static func channel(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


static func luminance(c: Color) -> float:
	return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)


static func ratio(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func pair(name: String, a: Color, b: Color) -> void:
	var r := ratio(a, b)
	check(r >= 4.5, "%s contrast %.2f below 4.5" % [name, r])


func collect(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append(c)
		collect(c, out)


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame

	pair("INK on PAPER", game.INK, game.PAPER)
	pair("INK on #fffaf0", game.INK, Color("#fffaf0"))
	pair("INK on #e4e8d8", game.INK, Color("#e4e8d8"))
	pair("#fffaf0 on ACCENT", Color("#fffaf0"), game.ACCENT)

	var nodes: Array = []
	collect(game, nodes)
	var buttons := 0
	for n in nodes:
		if not (n is Button):
			continue
		buttons += 1
		check(n.get_theme_color("font_color") == game.INK, "%s normal font colour is not INK" % n.name)
		check(n.get_theme_color("font_disabled_color") == game.INK, "%s disabled font colour is not INK" % n.name)
		for state in ["normal", "disabled"]:
			var box: StyleBoxFlat = n.get_theme_stylebox(state)
			if box != null:
				pair("%s %s background" % [n.name, state], game.INK, box.bg_color)
	check(buttons > 0, "no buttons found in scene")

	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Twin Target contrast failures: ", failures)
	quit(1 if failures else 0)
