extends SceneTree

const MIN_RATIO := 4.5

func _initialize() -> void:
	var pairs := [
		["#fff2d8", "#183f40"],
		["#183f40", "#fff2d8"],
		["#183f40", "#e8ca95"],
		["#fff2d8", "#476561"],
		["#183f40", "#d9a566"],
	]
	for pair in pairs:
		var ratio := contrast_ratio(Color(pair[0]), Color(pair[1]))
		if ratio < MIN_RATIO:
			push_error("contrast %s on %s is %.2f, below %.1f" % [pair[0], pair[1], ratio, MIN_RATIO])
			quit(1)
			return
	print("PASS contrast")
	quit(0)

func channel_luminance(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)

func relative_luminance(color: Color) -> float:
	return 0.2126 * channel_luminance(color.r) + 0.7152 * channel_luminance(color.g) + 0.0722 * channel_luminance(color.b)

func contrast_ratio(a: Color, b: Color) -> float:
	var la := relative_luminance(a)
	var lb := relative_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
