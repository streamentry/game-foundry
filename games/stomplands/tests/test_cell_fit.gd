extends SceneTree
## Every text line in a board cell (each building, Rubble) and in a Giant panel must
## fit its width with at least 4 px to spare, stay at 16 px or more, and sit in its
## own vertical slot below the line above it. Checked at 100%, 125% and 150% text.
## Prints "CellFit: N checks, M failures" and the tightest width spare found.
const Codes = preload("res://scripts/codes.gd")
const CellText = preload("res://scripts/cell_text.gd")
const BoardView = preload("res://scripts/board_view.gd")
const SCALES: Array = [1.0, 1.25, 1.5]
var checks: int = 0
var failures: int = 0
var tightest: float = 1e9


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


## Checks one set of lines (cell or panel) against a box of width w and height h.
func check_lines(label: String, font: Font, lines: Array, w: float, h: float) -> void:
	expect(not lines.is_empty(), "%s has text" % label)
	var sorted: Array = lines.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["top"]) < float(b["top"]))
	for i in range(sorted.size()):
		var line: Dictionary = sorted[i]
		var text: String = String(line["text"])
		var px: int = int(line["px"])
		var top: float = float(line["top"])
		var width: float = CellText.width_of(font, text, px)
		var spare: float = w - width
		tightest = minf(tightest, spare)
		expect(spare >= CellText.SPARE, "%s: '%s' at %d px is %.1f px wide in %.1f (needs 4 px spare)" % [label, text, px, width, w])
		expect(px >= CellText.MIN_PX, "%s: '%s' is %d px (16 px minimum)" % [label, text, px])
		expect(top >= 0.0 and top + float(px) <= h, "%s: '%s' lies inside the box (top %.1f, %d px, box %.1f)" % [label, text, top, px, h])
		if i + 1 < sorted.size():
			var next_top: float = float(sorted[i + 1]["top"])
			expect(top + float(px) <= next_top, "%s: '%s' overlaps the line below it (ends %.1f, next starts %.1f)" % [label, text, top + float(px), next_top])


func _run() -> void:
	var font: Font = ThemeDB.fallback_font
	var board := BoardView.new()
	board.size = Vector2(352.0, 352.0)
	var side: float = board.cell_side()
	for scale in SCALES:
		for code in range(Codes.HUT, Codes.RUBBLE + 1):
			var label: String = "%s at %d%%" % [String(Codes.NAMES[code]), roundi(scale * 100.0)]
			check_lines(label, font, CellText.cell_lines(font, code, side, scale), side, side)
		for wild in [false, true]:
			for power in [3, 42, 100]:
				var panel: String = "%s power %d at %d%%" % ["Wild Giant" if wild else "Your Giant", power, roundi(scale * 100.0)]
				var lines: Array = CellText.giant_lines(font, wild, power, 2.0 * side, 2.0 * side, scale)
				check_lines(panel, font, lines, 2.0 * side, 2.0 * side)
	board.free()
	print("Cell side %.1f px. Tightest width spare %.1f px." % [side, tightest])
	print("CellFit: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
