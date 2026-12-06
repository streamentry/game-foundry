extends SceneTree
## WCAG 2.x contrast check for every text/background pair the game uses.
## Shared mindful-mechanics kit; copy into games/<slug>/tests/.
## Requires scripts/palette.gd with: const TEXT_PAIRS: Array = [[fg: Color, bg: Color, "where used"], ...]
## covering every Label/Button state (normal, hover, pressed, disabled, focus)
## and every text drawn on the board. Normal text needs 4.5:1.

const Palette = preload("res://scripts/palette.gd")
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
	expect(absf(ratio(Color.BLACK, Color.WHITE) - 21.0) < 0.01, "black on white is 21:1")
	expect(Palette.TEXT_PAIRS.size() >= 4, "palette lists at least four text pairs")
	for pair in Palette.TEXT_PAIRS:
		var r: float = ratio(pair[0], pair[1])
		expect(r >= 4.5, "%s contrast %.2f:1 >= 4.5:1" % [pair[2], r])
	expect(Palette.HC_TEXT_PAIRS.size() >= 4, "high-contrast palette lists at least four text pairs")
	for pair in Palette.HC_TEXT_PAIRS:
		var hc_ratio: float = ratio(pair[0], pair[1])
		expect(hc_ratio >= 7.0, "%s contrast %.2f:1 >= 7.0:1" % [pair[2], hc_ratio])
	print("Contrast: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
