extends SceneTree
const R = preload("res://scripts/rules.gd")
const SAVE = "user://domino_quilt_v1.cfg"
const INK = Color("#203b48")
const FABRIC_A = Color("#a6cbbb")
const FABRIC_B = Color("#e9b9a0")
const IVORY = Color("#fff8e9")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	clear_save()
	var items := R.load_puzzles()
	check(items.size() == 24, "board count %d" % items.size())
	check_helpers(items[0])
	check_contrast()
	await scene_test()
	await old_save_test()
	clear_save()
	print("quilt checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

func check_helpers(p: Dictionary) -> void:
	var pair: Array = p.solution[0]
	var a := int(pair[0])
	var b := int(pair[1])
	var pairs := [[a, b]]
	check(R.partner(a, pairs) == b, "partner of a is b")
	check(R.partner(b, pairs) == a, "partner of b is a")
	var lone := 0
	while lone == a or lone == b:
		lone += 1
	check(R.partner(lone, pairs) == -1, "unpaired cell has no partner")
	check(R.partner(a, []) == -1, "empty pairs gives no partner")
	check(R.finished_count({"p-0": true, "d1-0": true, "p-3": false}) == 1, "finished_count counts practice keys only")
	check(R.finished_count({}) == 0, "finished_count of empty dict")

func side_of(i: int, q: int, w: int) -> String:
	if q == i + 1:
		return "right"
	if q == i - 1:
		return "left"
	if q == i + w:
		return "down"
	if q == i - w:
		return "up"
	return ""

# Checks that the partner-facing corners are square, the partner-facing edge
# has no border and a 2 px expand margin, and everything else is standard.
func check_joined_style(s: StyleBoxFlat, side: String, detail: String) -> void:
	var corners := {
		"right": ["top_right", "bottom_right"],
		"left": ["top_left", "bottom_left"],
		"up": ["top_left", "top_right"],
		"down": ["bottom_left", "bottom_right"],
	}
	var edges := {"right": "right", "left": "left", "up": "top", "down": "bottom"}
	var radii := {
		"top_left": s.corner_radius_top_left,
		"top_right": s.corner_radius_top_right,
		"bottom_left": s.corner_radius_bottom_left,
		"bottom_right": s.corner_radius_bottom_right,
	}
	for c in radii.keys():
		var want := 0 if c in corners[side] else 8
		check(radii[c] == want, "%s corner %s is %d, want %d" % [detail, c, radii[c], want])
	var margins := {
		"left": s.expand_margin_left,
		"right": s.expand_margin_right,
		"top": s.expand_margin_top,
		"bottom": s.expand_margin_bottom,
	}
	var borders := {
		"left": s.border_width_left,
		"right": s.border_width_right,
		"top": s.border_width_top,
		"bottom": s.border_width_bottom,
	}
	for edge in margins.keys():
		var partner_edge: bool = edge == edges[side]
		check(absf(margins[edge] - (2.0 if partner_edge else 0.0)) < 0.001, "%s margin %s is %s" % [detail, edge, str(margins[edge])])
		check(borders[edge] == (0 if partner_edge else 1), "%s border %s is %d" % [detail, edge, borders[edge]])

func linear(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)

func luminance(c: Color) -> float:
	return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)

func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func check_contrast() -> void:
	for bg in [FABRIC_A, FABRIC_B, IVORY]:
		var ratio := contrast(INK, bg)
		print("contrast INK on %s = %.2f" % [bg.to_html(false), ratio])
		check(ratio >= 4.5, "contrast INK on %s is %.2f" % [bg.to_html(false), ratio])

func load_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	return game

func scene_test() -> void:
	var game = load_game()
	await process_frame
	game.open_board(0)
	game.reset_board()
	var pair: Array = game.p.solution[0]
	var a := int(pair[0])
	var b := int(pair[1])
	var w := int(game.p.w)
	game.tap(a)
	game.tap(b)
	check(game.pairs.size() == 1, "scene: pair placed")
	check_joined_style(game.cells[a].get_theme_stylebox("normal"), side_of(a, b, w), "cell a")
	check_joined_style(game.cells[b].get_theme_stylebox("normal"), side_of(b, a, w), "cell b")
	check_joined_style(game.tile_style(a, b, false), side_of(a, b, w), "tile_style a")
	game.undo()
	check(game.pairs.is_empty(), "scene: undo cleared pair")

	game.reset_board()
	check(not game.banner.visible, "banner hidden before solve")
	check(game.finished_label.text.contains("0 of 24"), "finished label starts at 0: %s" % game.finished_label.text)
	var taps := 0
	while not R.solved(game.p, game.pairs) and taps < 30:
		game.hint()
		taps += 1
	check(R.solved(game.p, game.pairs), "scene: hints solved board 0")
	check(game.banner.visible, "scene: banner visible when solved")
	check(game.banner.text.contains("QUILT COMPLETE"), "scene: banner text %s" % game.banner.text)
	check(game.banner.text.contains("Board 01"), "scene: banner names board: %s" % game.banner.text)

	var fills := {}
	for i in range(game.cells.size()):
		if R.partner(i, game.pairs) >= 0:
			var s: StyleBoxFlat = game.cells[i].get_theme_stylebox("normal")
			fills[s.bg_color.to_html(false)] = true
	check(fills.size() == 2, "scene: two distinct fabrics among placed cells, got %d" % fills.size())
	check(fills.has(FABRIC_A.to_html(false)) and fills.has(FABRIC_B.to_html(false)), "scene: fabrics are A and B")
	check(game.finished_label.text.contains("1 of 24"), "scene: finished label 1 of 24: %s" % game.finished_label.text)

	game.queue_free()
	await process_frame

	var again = load_game()
	await process_frame
	check(R.finished_count(again.finished) == 1, "persist: finished count still 1")
	check(again.finished_label.text.contains("1 of 24"), "persist: label shows 1 of 24: %s" % again.finished_label.text)
	again.queue_free()
	await process_frame
	clear_save()

func old_save_test() -> void:
	clear_save()
	var cfg := ConfigFile.new()
	cfg.set_value("state", "version", 1)
	cfg.set_value("state", "boards", {})
	cfg.set_value("state", "practice", 0)
	cfg.set_value("state", "large", false)
	check(cfg.save(SAVE) == OK, "old save written")
	var game = load_game()
	await process_frame
	check(game.finished.is_empty(), "old save: finished defaults to empty")
	check(R.finished_count(game.finished) == 0, "old save: finished count 0")
	check(game.finished_label.text.contains("0 of 24"), "old save: label 0 of 24: %s" % game.finished_label.text)
	check(not game.p.is_empty(), "old save: board loaded")
	game.queue_free()
	await process_frame
	clear_save()

func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", detail)
	return ok
