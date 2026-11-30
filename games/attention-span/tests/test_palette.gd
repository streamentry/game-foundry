extends SceneTree
## Headless palette checks for Attention Span: every text pair in the standard and
## high-contrast palettes meets its WCAG target, recomputed here from the token values.
## Run with: godot --headless --path games/attention-span --script res://tests/test_palette.gd
const Palette = preload("res://scripts/palette.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## WCAG relative luminance of one colour.
static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


static func luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Text pairs as [label, text colour, background colour].
static func text_pairs(p: Dictionary) -> Array:
	var out: Array = [
		["ink on bg", p["ink"], p["bg"]],
		["ink on surface", p["ink"], p["surface"]],
		["ink on surface_alt", p["ink"], p["surface_alt"]],
		["ink on empty", p["ink"], p["empty"]],
		["ink on thread", p["ink"], p["thread"]],
		["ink_muted on surface", p["ink_muted"], p["surface"]],
		["ink_muted on empty", p["ink_muted"], p["empty"]],
		["doom_ink on doom", p["doom_ink"], p["doom"]],
		["accent_text on bg", p["accent_text"], p["bg"]],
		["accent_text on surface", p["accent_text"], p["surface"]],
		["accent_ink on accent", p["accent_ink"], p["accent"]],
	]
	for i in 3:
		out.append(["ink on noise %d" % (i + 1), p["ink"], p["noise"][i]])
	for i in 4:
		out.append(["focus ink on focus %d" % (i + 5), p["focus_ink"][i], p["focus"][i]])
	return out


func _initialize() -> void:
	var std: Dictionary = Palette.STANDARD
	var hc: Dictionary = Palette.HIGH_CONTRAST
	expect(std.keys().size() == hc.keys().size(), "both palettes define the same tokens")
	for key in std.keys():
		expect(hc.has(key), "high contrast defines " + str(key))
	expect(Palette.for_mode(true) == hc and Palette.for_mode(false) == std, "for_mode picks the palette")

	for pair in text_pairs(std):
		expect(contrast(pair[1], pair[2]) >= 4.5, "standard %s is at least 4.5:1 (%.2f)" % [pair[0], contrast(pair[1], pair[2])])
	for pair in text_pairs(hc):
		var ratio: float = contrast(pair[1], pair[2])
		expect(ratio >= 7.0, "high contrast %s is at least 7:1 (%.2f)" % [pair[0], ratio])

	expect(contrast(hc["edge"], hc["bg"]) >= 3.0, "high contrast tile edge is at least 3:1 on the page")
	expect(contrast(hc["aura"], hc["surface"]) >= 3.0, "high contrast pause outline is at least 3:1 on the frame")
	expect(int(hc["edge_width"]) == 2 and int(std["edge_width"]) == 1, "high contrast edges are 2 px, standard 1 px")
	expect(hc["noise"].size() == 3 and hc["focus"].size() == 4, "tier palettes have 3 noise and 4 focus fills")
	expect(hc["focus_ink"].size() == 4, "every focus tier has an ink colour")

	print("Palette: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
