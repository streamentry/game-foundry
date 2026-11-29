extends RefCounted
## Original Stomplands palette: sunlit toy city, warm ink, paper cards.
## Every text pairing is checked against 4.5:1 in tests/test_scene.gd.

const PAPER := Color("#FFF4DC")
const INK := Color("#1E1A14")
const ACCENT_TEXT := Color("#7A3B24")
const FRAME := Color("#8A6E4B")
const CELL := Color("#E9DFC7")
const TIER_1 := Color("#F6E3A6")
const TIER_2 := Color("#EDC66E")
const TIER_3 := Color("#E2A24C")
const TIER_4 := Color("#D9803D")
const TIER_5 := Color("#7A3B24")
const RUBBLE := Color("#5B5246")
const YOUR_GIANT := Color("#2A6F62")
const WILD_GIANT := Color("#8E2C4E")
const BUTTON := Color("#2A5F86")
const BUTTON_ALT := Color("#E9DFC7")
const FOCUS := Color("#D17A00")


static func tier_fill(tier: int) -> Color:
	var fills: Array = [TIER_1, TIER_2, TIER_3, TIER_4, TIER_5]
	return fills[clampi(tier, 1, 5) - 1]


static func fill_for(code: int) -> Color:
	if code == 0:
		return CELL
	if code == 6:
		return RUBBLE
	return tier_fill(code)


static func ink_for(code: int) -> Color:
	if code == 6 or code == 5:
		return PAPER
	return INK


static func luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func contrast(a: Color, b: Color) -> float:
	var hi: float = maxf(luminance(a), luminance(b))
	var lo: float = minf(luminance(a), luminance(b))
	return (hi + 0.05) / (lo + 0.05)


static func _linear(v: float) -> float:
	if v <= 0.03928:
		return v / 12.92
	return pow((v + 0.055) / 1.055, 2.4)
