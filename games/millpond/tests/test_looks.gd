extends SceneTree
## Contrast in both looks and on every sheet: text 4.5:1 (3:1 from 24 px), 7:1 with High
## contrast; board marks 3:1 against what they are drawn on. test_contrast.gd covers only
## the first screen.
const Display = preload("res://scripts/kit/display.gd")
const Palette = preload("res://scripts/palette.gd")
## [mark, surface] pairs that carry meaning on the board.
const MARKS := [["chalk", "slate"], ["chalk_soft", "slate"], ["wet", "slate"], ["ember", "slate"],
	["lime", "slate"], ["basalt_mark", "slate"], ["lime_mark", "lime"], ["basalt_mark", "basalt"],
	["on_ember", "ember"], ["on_reed", "reed"], ["ink", "panel"], ["soft", "panel"], ["slate_edge", "chalk"]]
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
	for pal in [Palette.MORNING, Palette.NIGHT]:
		for m in MARKS:
			var r := Display.ratio(pal[m[0]], pal[m[1]])
			expect(r >= 3.0, "%s on %s is %.2f:1" % [m[0], m[1], r])
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await process_frame
	for look in ["morning", "night"]:
		s.data["look"] = look
		for high in [false, true]:
			Display.set_high_contrast(high)
			for mode in ["place", "menu", "help", "win", "mill", "lose"]:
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
