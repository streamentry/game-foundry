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

const TIER_NAMES: Array = ["", "Pickpocket", "Smash & Grab", "Joyride", "Boost Car",
	"Jewel Job", "Armored Van", "Vault Heist", "Big Score"]
const TIER_GLYPHS: Array = ["", "●", "■", "▲", "◆", "★", "●", "■", "▲"]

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
const SPECIAL_GLYPHS: Dictionary = {
	PATROL: "▼", GETAWAY: "►", DRIVER: "◀", PLANNER: "✚", CREW: "✦",
}


static func is_tier(code: int) -> bool:
	return code >= 1 and code <= MAX_TIER


static func name_of(code: int) -> String:
	if is_tier(code):
		return str(TIER_NAMES[code])
	return str(SPECIAL_NAMES.get(code, ""))


static func glyph_of(code: int) -> String:
	if is_tier(code):
		return str(TIER_GLYPHS[code])
	return str(SPECIAL_GLYPHS.get(code, ""))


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
