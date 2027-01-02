extends "res://tests/harness.gd"
## The safe area: the kit's inset arithmetic for real phone shapes, and that this game keeps
## everything read or touched inside the inset frame, on the table and on every sheet, while
## the table and the sheets' backdrop run to the edges.

const SafeArea = preload("res://scripts/kit/safe_area.gd")


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.6


func run() -> void:
	label = "test_safe_area"
	# iPhone portrait: 1206x2622 px, safe area 62 pt top / 34 pt bottom at 3x.
	var scale := 1206.0 / 414.0
	var vis := Vector2(414.0, 2622.0 / scale)
	var i: Dictionary = SafeArea.compute(Rect2(0, 186, 1206, 2622 - 186 - 102), Vector2.ZERO, Vector2(scale, scale), vis)
	expect(near(i["top"], 63.85), "Dynamic Island top inset in canvas units, got %s" % i["top"])
	expect(near(i["bottom"], 35.01), "home indicator bottom inset, got %s" % i["bottom"])
	expect(near(i["left"], 0.0) and near(i["right"], 0.0), "no side insets in portrait")
	var se := 750.0 / 375.0
	var j: Dictionary = SafeArea.compute(Rect2(0, 0, 750, 1334), Vector2.ZERO, Vector2(se, se), Vector2(375, 667))
	expect(near(j["top"], 0.0) and near(j["bottom"], 0.0), "a phone with a home button has no insets")
	var z: Dictionary = SafeArea.compute(Rect2(), Vector2.ZERO, Vector2.ONE, Vector2(414, 896))
	expect(near(z["top"], 0.0), "an empty safe rect yields zero")
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(src.contains("SafeArea.apply(frame)") and src.contains("size_changed.connect(_inset)"), "main.gd insets its frame with the kit, and again when the window changes")
	src = FileAccess.get_file_as_string("res://scripts/sheet.gd")
	expect(src.contains("SafeArea.apply(content)") and src.contains("size_changed.connect(_inset)"), "every sheet insets its content with the kit, and again when the window changes")

	# With a notch and a home indicator: every state stays inside.
	fresh()
	var main := await launch(Vector2i(390, 844))
	var frame: Control = main.frame
	expect(frame.anchor_right == 1.0 and frame.anchor_bottom == 1.0, "the frame spans the window before insets")
	var table := main.get_node("TableTop") as Control
	var safe := Rect2(0, 59.0, canvas(main).x, canvas(main).y - 93.0)
	for state: String in Qa.MODES:
		await visit(main, state)
		frame.offset_top = 59.0
		frame.offset_bottom = -34.0
		if main.sheet != null:
			main.sheet.content.offset_top = 59.0
			main.sheet.content.offset_bottom = -34.0
		await settle(3)
		expect(near(frame.get_global_rect().position.y, 59.0) and near(frame.get_global_rect().size.y, safe.size.y), "%s: the frame is inset by 59 and 34" % state)
		expect(table.get_global_rect().size.y >= canvas(main).y - 0.5, "%s: the table still runs to the edges" % state)
		var under: Node = main.sheet.content if main.sheet != null else frame
		var out: Array[String] = []
		var looked := 0
		for node in shown(under):
			var c := node as Control
			if c.size.x <= 0.0 or c.size.y <= 0.0 or inside_scroll(c) or c is ScrollBar:
				continue
			looked += 1
			var r := c.get_global_rect()
			if r.position.y < safe.position.y - 0.5 or r.end.y > safe.end.y + 0.5:
				out.append("%s %d..%d" % [describe(c), int(r.position.y), int(r.end.y)])
		expect(looked > 3, "%s: controls were looked at (%d)" % [state, looked])
		expect(out.is_empty(), "%s: everything stays between the notch and the home indicator; outside: %s" % [state, ", ".join(out.slice(0, 4))])
	await quit_scene(main)
	fresh()
