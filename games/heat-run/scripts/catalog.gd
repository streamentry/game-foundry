extends RefCounted
## Names, glyphs and palette for Heat Run. Data only, no logic.

const EMPTY: int = 0
const PICKPOCKET: int = 1
const SMASH: int = 2
const MAX_TIER: int = 8
const PATROL: int = 20
const GETAWAY: int = 21
const DRIVER: int = 22
const PLANNER: int = 23
const CREW: int = 24

const TIER_NAMES: Array = ["", "Petty Theft", "Smash & Grab", "Joyride", "Boost Car",
	"Jewel Job", "Armored Van", "Vault Heist", "Big Score"]
# Drawn shapes instead of text glyphs: the built-in font has no geometric symbols.
const TIER_SHAPES: Array = ["", "circle", "square", "up", "diamond", "star", "circle", "square", "up"]
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]
## Smallest font size the game ever uses (the 100% base size for body text).
const BASE_PX: int = 16

# Palette. Every text pair is documented with its contrast ratio in DESIGN.md.
const BG: Color = Color("#1D2A38")
const PANEL: Color = Color("#263649")
const EDGE: Color = Color("#3A4F66")
const BUTTON: Color = Color("#34495F")
const INK: Color = Color("#F5ECDB")
const MUTED: Color = Color("#C9D2DE")
const BRASS: Color = Color("#E8B95A")
const TILE_INK: Color = Color("#141C26")
const EMPTY_FILL: Color = Color("#2A3B50")
const PIP_OFF: Color = Color("#3A4F66")
const TIER_FILLS: Array = [Color("#F2E8D5"), Color("#EED9A8"), Color("#E8C36B"),
	Color("#F0A45A"), Color("#E0854A"), Color("#D26A3E"), Color("#E0604A"), Color("#F04E4E")]
const SPECIAL_FILLS: Dictionary = {
	PATROL: "#2F5D8A", GETAWAY: "#256A61", DRIVER: "#3F6A33", PLANNER: "#6B4C8C", CREW: "#8A5A2B",
}
const SPECIAL_NAMES: Dictionary = {
	PATROL: "Patrol", GETAWAY: "Getaway Car", DRIVER: "Driver", PLANNER: "Planner", CREW: "Crew",
}
const SPECIAL_SHAPES: Dictionary = {
	PATROL: "down", GETAWAY: "right", DRIVER: "left", PLANNER: "plus", CREW: "sparkle",
}
const SPECIAL_RULES: Dictionary = {
	PATROL: "Patrol car, moves against your swipe",
	GETAWAY: "Getaway Car, removes a Patrol it drives into",
	DRIVER: "Driver, forms a Crew with a Planner",
	PLANNER: "Planner, forms a Crew with a Driver",
	CREW: "Crew, clears every Patrol in its row",
}


static func is_tier(code: int) -> bool:
	return code >= 1 and code <= MAX_TIER


static func name_of(code: int) -> String:
	if is_tier(code):
		return str(TIER_NAMES[code])
	return str(SPECIAL_NAMES.get(code, ""))


## Shape name drawn by glyph_shape.gd: circle, square, up, diamond, star, down, right, left, plus, sparkle.
static func shape_of(code: int) -> String:
	if is_tier(code):
		return str(TIER_SHAPES[code])
	return str(SPECIAL_SHAPES.get(code, ""))


## Plain-language description used for screen readers.
static func access_text(code: int) -> String:
	if code == EMPTY:
		return "empty"
	if is_tier(code):
		return "%s, tier %d" % [name_of(code), code]
	return str(SPECIAL_RULES.get(code, ""))


## Font size in px for a base size at a text scale. Never below the base.
static func px(base: int, scale: float) -> int:
	return maxi(base, roundi(float(base) * scale))


static func valid_scale(value: float) -> bool:
	for s in TEXT_SCALES:
		if absf(float(s) - value) < 0.001:
			return true
	return false


static func tier_text(code: int) -> String:
	if is_tier(code):
		return "Tier %d" % code
	if code == EMPTY:
		return ""
	return "Special"


static func fill_of(code: int) -> Color:
	if is_tier(code):
		return TIER_FILLS[code - 1]
	if code == EMPTY:
		return EMPTY_FILL
	return Color(str(SPECIAL_FILLS.get(code, "#2A3B50")))


static func ink_of(code: int) -> Color:
	return TILE_INK if is_tier(code) else INK


static func heat_color(heat: int) -> Color:
	if heat >= 4:
		return Color("#E0604A")
	if heat >= 3:
		return Color("#F0A45A")
	return BRASS
