extends SceneTree
## WCAG contrast check at the stricter 7:1 level for text, and 3:1 for non-text cues.
## No scene is needed: colors come straight from Palette.
const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Main = preload("res://scripts/main.gd")
const TEXT_MIN: float = 7.0
const CUE_MIN: float = 3.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


static func lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


static func luminance(c: Color) -> float:
	return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)


static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _check(fg: Color, bg: Color, label: String, minimum: float) -> void:
	var ratio: float = contrast(fg, bg)
	print("%-34s %6.2f  (min %.1f)" % [label, ratio, minimum])
	expect(ratio >= minimum, "%s contrast %.2f below %.1f" % [label, ratio, minimum])


func _initialize() -> void:
	var text_pairs: Array = [
		[Palette.INK, Palette.BG, "INK / BG"],
		[Palette.MUTED, Palette.BG, "MUTED / BG"],
		[Palette.ACCENT, Palette.BG, "ACCENT / BG"],
		[Palette.DARK_INK, Palette.ACCENT, "DARK_INK / ACCENT"],
		[Palette.INK, Palette.BUTTON, "INK / BUTTON"],
		[Palette.INK, Palette.PANEL, "INK / PANEL"],
		[Palette.MUTED, Palette.PANEL, "MUTED / PANEL"],
		[Palette.ACCENT, Palette.PANEL, "ACCENT / PANEL"],
		[Palette.INK, Palette.ROAD_CELL, "INK / ROAD_CELL"],
		[Palette.INK, Palette.OVERRIDE_FILL, "INK / OVERRIDE_FILL"],
		[Palette.ACCENT, Palette.OVERRIDE_FILL, "ACCENT / OVERRIDE_FILL"],
		[Palette.DARK_INK, Palette.ALERT, "DARK_INK / ALERT"],
	]
	for pair in text_pairs:
		_check(pair[0], pair[1], pair[2], TEXT_MIN)
	for i in Palette.TIER_FILL.size():
		_check(Palette.DARK_INK, Palette.TIER_FILL[i], "DARK_INK / TIER_FILL[%d]" % i, TEXT_MIN)

	var cue_pairs: Array = [
		[Palette.ALERT, Palette.ROAD_CELL, "ALERT / ROAD_CELL (cue)"],
		[Palette.RING, Palette.ROAD_CELL, "RING / ROAD_CELL (cue)"],
		[Palette.ACCENT, Palette.ROAD_CELL, "ACCENT / ROAD_CELL (cue)"],
	]
	for pair in cue_pairs:
		_check(pair[0], pair[1], pair[2], CUE_MIN)

	# How to play states the spawn odds in words; they must match rules.gd (D1).
	var scooter: int = Rules.SPAWN_SCOOTER_BELOW
	var ebike: int = Rules.SPAWN_EBIKE_BELOW - Rules.SPAWN_SCOOTER_BELOW
	var override_pct: int = 100 - Rules.SPAWN_EBIKE_BELOW
	expect(Main.HOW_TO.contains("usually a Scooter, sometimes an E-Bike, and now and then an Override"), "How to play states the spawn odds")
	expect(scooter > 50 and ebike > override_pct and override_pct > 0, "odds words match: Scooter usual, E-Bike sometimes, Override rarest")

	print("Contrast7: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
