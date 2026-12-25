extends SceneTree
## Contrast in both looks and on every sheet: text 4.5:1 (3:1 from 24 px), 7:1 with High
## contrast; board marks 3:1 against what they are drawn on. test_contrast.gd covers only
## the first screen.
const Display = preload("res://scripts/kit/display.gd")
const Sewn = preload("res://scripts/sewn.gd")
const Palette = preload("res://scripts/palette.gd")
## [mark, surface] pairs that carry meaning on the board.
const MARKS := [["eyelet", "felt"], ["eyelet", "nap"], ["lit", "felt"], ["lit", "nap"], ["on_lit", "lit"], ["on_tape", "tape"],
	["key", "ground"], ["on_key", "key"], ["ink", "panel"]]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("looks watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	for pal in [Palette.DAY, Palette.DUSK]:
		for m in MARKS:
			var r := Display.ratio(pal[m[0]], pal[m[1]])
			expect(r >= 3.0, "%s on %s is %.2f:1" % [m[0], m[1], r])
		for kind in 6:
			for cloth in ["felt", "nap"]:
				var on: float = Display.ratio(Palette.FACE[kind], pal[cloth])
				expect(on >= 3.0, "button %d on %s is %.2f:1" % [kind, cloth, on])
			var mark := Display.ratio(Palette.THREAD[kind], Palette.FACE[kind])
			expect(mark >= 3.0, "the holes of button %d are %.2f:1" % [kind, mark])
	_shapes()
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await process_frame
	for look in ["day", "dusk"]:
		s.data["look"] = look
		for high in [false, true]:
			Display.set_high_contrast(high)
			for mode in ["aim", "menu", "help", "win", "six"]:
				s.rebuild()
				s.qa_mode(mode)
				for i in 3:
					await process_frame
				var low := Display.contrast_failures(s, 7.0 if high else 4.5, 7.0 if high else 3.0)
				expect(low.is_empty(), "%s %s%s: %s" % [look, mode, " high contrast" if high else "", "; ".join(low)])
				s.sheets.close_sheets()
	Display.clear_saved()
	s.queue_free()
	await process_frame
	print("looks checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Without colour: every kind of button has its own outline and its own holes.
func _shapes() -> void:
	for a in 6:
		for b in range(a + 1, 6):
			var worst := 0.0
			for i in 72:
				var d := Vector2.from_angle(TAU * i / 72.0)
				worst = maxf(worst, absf(_reach(Sewn.outline(a), d) - _reach(Sewn.outline(b), d)))
			expect(worst >= 0.07, "outlines %d and %d differ (%.2f of the radius)" % [a, b, worst])
			expect(Sewn.HOLES[a] != Sewn.HOLES[b], "holes %d and %d differ" % [a, b])


func _reach(shape: PackedVector2Array, d: Vector2) -> float:
	var hit := 0.0
	for i in shape.size():
		var x: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, d * 2.0, shape[i], shape[(i + 1) % shape.size()])
		if x != null:
			hit = maxf(hit, (x as Vector2).length())
	return hit
