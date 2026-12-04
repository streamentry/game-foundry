extends SceneTree
## WCAG 2.x contrast ratio for the game's text/background pairs (threshold 4.5:1).

const MIN_RATIO := 4.5
## Muted slate for disabled text. The previous #62747b measured 3.59:1 on
## PRESSED (#eadbc4), so it is replaced by a darker slate that clears 4.5:1
## on PRESSED and IVORY.
const DISABLED := Color("#4a5a61")

const PAPER := "#f8f0df"
const IVORY := "#fffaf0"
const PRESSED := "#eadbc4"
const INK := "#253d46"
const BRICK := "#9a452b"
const GREEN := "#286047"

var checks: int = 0
var failures: int = 0
var lowest_ratio: float = INF
var lowest_label: String = ""


func channel_linear(c: float) -> float:
	if c <= 0.03928:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)


func relative_luminance(col: Color) -> float:
	return 0.2126 * channel_linear(col.r) + 0.7152 * channel_linear(col.g) + 0.0722 * channel_linear(col.b)


func contrast_ratio(fg: Color, bg: Color) -> float:
	var l1 := relative_luminance(fg)
	var l2 := relative_luminance(bg)
	var hi := maxf(l1, l2)
	var lo := minf(l1, l2)
	return (hi + 0.05) / (lo + 0.05)


func check_pair(label: String, fg: Color, bg: Color) -> void:
	checks += 1
	var ratio := contrast_ratio(fg, bg)
	if ratio < lowest_ratio:
		lowest_ratio = ratio
		lowest_label = label
	var ratio_text := "%.2f:1" % ratio
	var fg_hex := "#" + fg.to_html(false)
	var bg_hex := "#" + bg.to_html(false)
	if ratio >= MIN_RATIO:
		print("PASS %s %s (%s on %s) >= %.1f:1" % [label, ratio_text, fg_hex, bg_hex, MIN_RATIO])
	else:
		failures += 1
		printerr("FAIL %s %s (%s on %s) below %.1f:1" % [label, ratio_text, fg_hex, bg_hex, MIN_RATIO])


func _initialize() -> void:
	check_pair("INK on PAPER", Color(INK), Color(PAPER))
	check_pair("INK on IVORY", Color(INK), Color(IVORY))
	check_pair("INK on PRESSED", Color(INK), Color(PRESSED))
	check_pair("BRICK on PAPER", Color(BRICK), Color(PAPER))
	check_pair("BRICK on IVORY", Color(BRICK), Color(IVORY))
	check_pair("GREEN on PAPER", Color(GREEN), Color(PAPER))
	check_pair("GREEN on IVORY", Color(GREEN), Color(IVORY))
	check_pair("DISABLED on PRESSED", DISABLED, Color(PRESSED))
	check_pair("DISABLED on IVORY", DISABLED, Color(IVORY))
	print("lowest contrast %.2f:1 (%s)" % [lowest_ratio, lowest_label])
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
