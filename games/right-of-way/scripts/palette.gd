extends RefCounted
## "Night street map" palette. Original colors; no real transit or brand colors.
## Text pairs are checked for at least 4.5:1 contrast in tests/test_scene.gd.
const BG: Color = Color("#0C1419")
const PANEL: Color = Color("#132029")
const ROAD: Color = Color("#16232C")
const ROAD_CELL: Color = Color("#1D303C")
const INK: Color = Color("#E9F1F4")
const MUTED: Color = Color("#A9BCC7")
const ACCENT: Color = Color("#FFC857")
const DARK_INK: Color = Color("#0C1419")
const ALERT: Color = Color("#FF8A7A")
const RING: Color = Color("#5FD4C4")
const BUTTON: Color = Color("#24404F")
const OVERRIDE_FILL: Color = Color("#2B2118")
## Light tier fills, index tier - 1. Dark ink sits on all of them.
const TIER_FILL: Array = [
	Color("#FFE08A"), Color("#B9F2A6"), Color("#A9E4FF"), Color("#CDB8FF"),
	Color("#FFC2A6"), Color("#F7F3A1"), Color("#9DE8D6"), Color("#FFFFFF"),
]
