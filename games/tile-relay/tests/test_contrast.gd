extends SceneTree
## WCAG 2.x contrast floor (QA checklist U3/A2): every ink-on-surface pair the
## game draws must reach 4.5:1, and every Label/Button in the real main scene
## must use the ink colour.
const INK := Color("#19383E")
const PAPER := Color("#E9F2EF")
const IVORY := Color("#FFFDF4")
const PRESSED := Color("#D1E2DB")
const PEACH := Color("#F3C99A")
const EMPTY_MODULATE := Color("#B4C9C2")
const MIN_RATIO := 4.5
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func channel(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


func luminance(c: Color) -> float:
	return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)


func ratio(a: Color, b: Color) -> float:
	var hi := maxf(luminance(a), luminance(b))
	var lo := minf(luminance(a), luminance(b))
	return (hi + 0.05) / (lo + 0.05)


## Component-wise multiply, the way a modulate tints a surface.
func tint(base: Color, mod: Color) -> Color:
	return Color(base.r * mod.r, base.g * mod.g, base.b * mod.b, 1.0)


func check_pair(name: String, bg: Color) -> void:
	var r := ratio(INK, bg)
	print("contrast %-32s %.2f:1" % [name, r])
	expect(r >= MIN_RATIO, "%s is %.2f:1, needs %.1f:1" % [name, r, MIN_RATIO])


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	check_pair("ink on paper", PAPER)
	check_pair("ink on ivory", IVORY)
	check_pair("ink on pressed/disabled fill", PRESSED)
	check_pair("ink on peach selected tile", tint(IVORY, PEACH))
	check_pair("ink on empty cell", tint(PRESSED, EMPTY_MODULATE))
	await scene_text_check()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func scene_text_check() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(3):
		await process_frame
	var seen := 0
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is Button):
			continue
		seen += 1
		var has: bool = node.has_theme_color_override("font_color")
		expect(has, "%s %s has no font_color override" % [node.get_class(), node.name])
		if has:
			var got: Color = node.get_theme_color("font_color")
			expect(got.is_equal_approx(INK), "%s %s font_color %s is not INK" % [node.get_class(), node.name, got.to_html(false)])
	expect(seen > 0, "scene has labels or buttons to check")
	print("scene text colour checks: %d controls" % seen)
	scene.queue_free()
	await process_frame
