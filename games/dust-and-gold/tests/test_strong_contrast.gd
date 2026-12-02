extends SceneTree
## Strong contrast mode: every text pair it draws reaches 7:1, and the strong theme keeps the
## same button sizes and margins as the default theme, so the layout does not move.

const Palette = preload("res://scripts/palette.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func ratio(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _initialize() -> void:
	expect(Palette.STRONG_TEXT_PAIRS.size() >= 9, "strong mode lists at least nine text pairs")
	for pair in Palette.STRONG_TEXT_PAIRS:
		var r: float = ratio(pair[0], pair[1])
		expect(r >= 7.0, "%s contrast %.2f:1 >= 7:1" % [pair[2], r])

	var strong: Theme = UiTheme.make(1.0, true)
	var normal: Theme = UiTheme.make(1.0, false)
	expect(strong.get_color("font_disabled_color", "Button") == Palette.INK, "strong disabled button text is full ink")
	expect(normal.get_color("font_disabled_color", "Button") == Palette.DISABLED_INK, "default disabled button text keeps the disabled ink")

	var strong_box: StyleBoxFlat = strong.get_stylebox("normal", "Button")
	var default_box: StyleBoxFlat = normal.get_stylebox("normal", "Button")
	expect(strong_box.content_margin_left == default_box.content_margin_left, "strong button left content margin matches default")
	expect(strong_box.content_margin_right == default_box.content_margin_right, "strong button right content margin matches default")
	expect(strong_box.content_margin_top == default_box.content_margin_top, "strong button top content margin matches default")
	expect(strong_box.content_margin_bottom == default_box.content_margin_bottom, "strong button bottom content margin matches default")
	expect(strong_box.border_width_left == 2 and default_box.border_width_left == 1, "strong buttons carry a 2 px border, default 1 px")

	print("Dust & Gold strong contrast: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
