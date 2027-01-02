extends "res://tests/harness.gd"
## Contrast on every named state, not only the first: each visible text control reaches 4.5:1
## against the surface behind it (3:1 from 24 px), and 7:1 with High contrast on; switching it
## off gives the design's own colours back. The measuring is the kit's
## (Display.contrast_failures). The colours that are only ever drawn are measured as pairs.

const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0


func run() -> void:
	label = "test_contrast"
	fresh()
	var main := await launch()
	for state: String in Qa.MODES:
		await visit(main, state)
		var low := Display.contrast_failures(main, NORMAL, LARGE)
		expect(low.is_empty(), "%s: text contrast is at least %.1f:1 (large %.1f:1); low: %s" % [state, NORMAL, LARGE, "; ".join(low)])
		main.set_setting("high_contrast", true)
		await settle(2)
		var high := Display.contrast_failures(main, HIGH, HIGH)
		expect(high.is_empty(), "%s: High contrast reaches %.1f:1; low: %s" % [state, HIGH, "; ".join(high)])
		main.set_setting("high_contrast", false)
		await settle(2)
		var again := Display.contrast_failures(main, NORMAL, LARGE)
		expect(again.size() == low.size(), "%s: switching High contrast off restores the design colours" % state)
	await quit_scene(main)
	# Drawn pairs (no Label involved): [ink, surface, least ratio, what].
	var pairs := [
		[P.SHELL, P.TABLE, 7.0, "shell text on the table"],
		[P.SHELL, P.PANEL, 7.0, "shell text on a panel"],
		[P.SHELL, P.LAPIS_BRIGHT, 4.5, "shell text on a chosen switch"],
		[P.SHELL_SOFT, P.PANEL, 7.0, "second-rank text on a panel"],
		[P.SHELL_SOFT, P.SHEET, 7.0, "second-rank text on a sheet"],
		[P.INK, P.IVORY, 7.0, "ink on the ivory key"],
		[P.GOLD, P.PANEL, 7.0, "the recipe's gold lines"],
		[P.GOLD, P.LAPIS, 3.0, "the can-move ring on lapis"],
		[P.SHELL, P.LAPIS, 4.5, "shell inlay on lapis"],
		[P.IVORY, P.LAPIS, 3.0, "the ivory piece on lapis"],
		[P.STONE_EDGE, P.LAPIS, 3.0, "the dark piece's rim on lapis"],
		[P.IVORY, P.STONE, 7.0, "the dark piece's ring and dots"],
		[P.INK, P.IVORY, 7.0, "the ivory piece's dots"],
		[P.IVORY, P.STONE, 7.0, "the two sides differ in tone"],
		[Color.WHITE, Color("#33518F"), 4.5, "a die's white point on its lightest face"],
		[P.CARNELIAN_SOFT, P.SHEET, 4.5, "the sixteen dots when hit"],
		[P.SHELL_SOFT, P.SHEET, 4.5, "the sixteen open dots"],
		[P.SHELL, P.CARNELIAN, 4.5, "the cross on the capture mark"],
		[P.SHELL, P.BED, 3.0, "the shell line round the board"],
	]
	for p: Array in pairs:
		var r := Display.ratio(p[0], p[1])
		expect(r >= float(p[2]), "%s is %.2f:1, at least %.1f:1" % [p[3], r, float(p[2])])
	fresh()
