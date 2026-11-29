extends RefCounted
## Text layout for one board cell and one Giant panel. Pure: the caller passes the
## font and the size of the cell. Every line gets its own vertical slot, so lines
## cannot overlap. A name is only broken where the table says so.

const Codes = preload("res://scripts/codes.gd")

const NAME_BASE: int = 16
const TIER_BASE: int = 22
const GIANT_NUMBER_BASE: int = 40
const MIN_PX: int = 16
const TOP_PAD: float = 3.0
const BOTTOM_PAD: float = 4.0
const LINE_GAP: float = 2.0
const TIER_GAP: float = 1.0
const SPARE: float = 4.0
const GIANT_PAD: float = 8.0
const GIANT_GAP: float = 3.0
## Baseline sits this far into a line's slot (cap height about 0.72 em).
const BASELINE: float = 0.8

## Candidate line breaks per building, tried in order. A single line always comes first.
const SPLITS: Dictionary = {
	Codes.HUT: [["Hut"]],
	Codes.SUBURB: [["Suburb"], ["Sub-", "urb"]],
	Codes.DOWNTOWN: [["Downtown"], ["Down", "town"]],
	Codes.TOWER: [["Tower"], ["Tow-", "er"]],
	Codes.SKYSCRAPER: [["Skyscraper"], ["Sky", "scraper"]],
}


static func scaled(px: int, scale: float) -> int:
	return roundi(float(px) * scale)


static func width_of(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func fits(font: Font, text: String, px: int, width: float) -> bool:
	return width_of(font, text, px) <= width - SPARE


## Every name line any building can show, for glyph checks.
static func candidate_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for code in SPLITS:
		for split in SPLITS[code]:
			for line in split:
				if not out.has(String(line)):
					out.append(String(line))
	return out


static func mark_text(code: int) -> String:
	var glyph: String = String(Codes.GLYPHS[code])
	if Codes.is_building(code):
		glyph += " " + str(code)
	return glyph


## Lines for one cell of side x side. Each entry is {"text", "px", "top"} with top
## measured from the cell's top edge. Empty cells give no lines.
static func cell_lines(font: Font, code: int, side: float, scale: float) -> Array:
	if code == Codes.EMPTY:
		return []
	var mark: String = mark_text(code)
	var want_tier: int = scaled(TIER_BASE, scale)
	if not SPLITS.has(code):
		var alone: Dictionary = _mark_line(font, mark, side, want_tier, 0.0)
		return [alone] if not alone.is_empty() else []
	var want_name: int = scaled(NAME_BASE, scale)
	for name_px in range(want_name, NAME_BASE - 1, -1):
		for split in SPLITS[code]:
			if not _names_fit(font, split, name_px, side):
				continue
			var names_bottom: float = TOP_PAD + float(split.size() * name_px) + float((split.size() - 1) * int(LINE_GAP))
			var tier: Dictionary = _mark_line(font, mark, side, want_tier, names_bottom + TIER_GAP)
			if tier.is_empty():
				continue
			return _names(split, name_px) + [tier]
	# Nothing fits: return the smallest layout so the tests can report it.
	var splits: Array = SPLITS[code]
	var last: Array = splits[splits.size() - 1]
	var fallback: Array = _names(last, NAME_BASE)
	fallback.append({"text": mark, "px": MIN_PX, "top": side - BOTTOM_PAD - float(MIN_PX)})
	return fallback


## Lines for a Giant panel of w x h: the title, the power number, and the word "power".
static func giant_lines(font: Font, wild: bool, power: int, w: float, h: float, scale: float) -> Array:
	var title: String = "Wild Giant" if wild else "Your Giant"
	var title_px: int = scaled(NAME_BASE, scale)
	while title_px > NAME_BASE and not (fits(font, title, title_px, w) and fits(font, "power", title_px, w)):
		title_px -= 1
	var number: String = str(power)
	var number_px: int = scaled(GIANT_NUMBER_BASE, scale)
	var title_bottom: float = GIANT_PAD + float(title_px)
	var power_top: float = h - GIANT_PAD - float(title_px)
	var band: float = power_top - title_bottom
	while number_px > GIANT_NUMBER_BASE and (float(number_px) + 2.0 * GIANT_GAP > band or not fits(font, number, number_px, w)):
		number_px -= 1
	var number_top: float = title_bottom + (band - float(number_px)) * 0.5
	return [
		{"text": title, "px": title_px, "top": GIANT_PAD},
		{"text": number, "px": number_px, "top": number_top},
		{"text": "power", "px": title_px, "top": power_top},
	]


static func _names_fit(font: Font, split: Array, px: int, side: float) -> bool:
	for line in split:
		if not fits(font, String(line), px, side):
			return false
	return true


static func _names(split: Array, px: int) -> Array:
	var out: Array = []
	for i in range(split.size()):
		out.append({"text": String(split[i]), "px": px, "top": TOP_PAD + float(i * (px + int(LINE_GAP)))})
	return out


## The tier mark sits at the bottom, at the largest size (down to 16 px) that fits its
## width and starts at or below min_top.
static func _mark_line(font: Font, mark: String, side: float, want: int, min_top: float) -> Dictionary:
	for px in range(want, MIN_PX - 1, -1):
		var top: float = side - BOTTOM_PAD - float(px)
		if top >= min_top and fits(font, mark, px, side):
			return {"text": mark, "px": px, "top": top}
	return {}
