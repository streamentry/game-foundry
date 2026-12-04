extends SceneTree
## WCAG 2.x contrast ratio for the game's text/background pairs (threshold 4.5:1).

const MIN_RATIO := 4.5

var checks: int = 0
var failures: int = 0


func channel_linear(c: float) -> float:
	if c <= 0.03928:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)


func relative_luminance(hex: String) -> float:
	var col := Color.html(hex)
	return 0.2126 * channel_linear(col.r) + 0.7152 * channel_linear(col.g) + 0.0722 * channel_linear(col.b)


func contrast_ratio(fg: String, bg: String) -> float:
	var l1 := relative_luminance(fg)
	var l2 := relative_luminance(bg)
	var hi := maxf(l1, l2)
	var lo := minf(l1, l2)
	return (hi + 0.05) / (lo + 0.05)


func check_pair(label: String, fg: String, bg: String) -> void:
	checks += 1
	var ratio := contrast_ratio(fg, bg)
	var ratio_text := "%.2f:1" % ratio
	if ratio >= MIN_RATIO:
		print("PASS %s %s (%s on %s) >= %.1f:1" % [label, ratio_text, fg, bg, MIN_RATIO])
	else:
		failures += 1
		printerr("FAIL %s %s (%s on %s) below %.1f:1" % [label, ratio_text, fg, bg, MIN_RATIO])


func _initialize() -> void:
	const PAPER := "#F6F0E4"
	const PALE := "#D6E8DE"
	const WHITE := "#FFFFFF"
	const TEAL := "#17665D"
	check_pair("INK on PAPER", "#202E36", PAPER)
	check_pair("NAVY on PAPER", "#193A48", PAPER)
	check_pair("TEAL on PAPER", TEAL, PAPER)
	check_pair("INK on PALE", "#202E36", PALE)
	check_pair("INK on WHITE", "#202E36", WHITE)
	check_pair("WHITE on TEAL", WHITE, TEAL)
	check_pair("disabled text on PAPER", "#52645F", PAPER)
	check_pair("TEAL on PALE", TEAL, PALE)
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
