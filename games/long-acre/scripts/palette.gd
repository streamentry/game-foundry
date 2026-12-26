extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.

const DAY := {
	"ground": Color("#F1ECDA"), "panel": Color("#E3DBC2"), "ink": Color("#22301F"),
	"soft": Color("#48573F"), "hedge": Color("#2C5B34"), "leaf": Color("#3F7746"),
	"on_hedge": Color("#F7F3E4"), "guide": Color("#BDB393"), "soil": Color("#E9E2CB"),
	"wheat": Color("#E3B04B"), "wheat_mark": Color("#7A4E0C"),
	"flax": Color("#86AED2"), "flax_mark": Color("#315B85"),
	"rust": Color("#B23F1B"), "on_rust": Color("#FFF7EC"), "shade": Color(0.10, 0.13, 0.08, 0.55),
}
const DUSK := {
	"ground": Color("#1A221C"), "panel": Color("#28332A"), "ink": Color("#F0EAD8"),
	"soft": Color("#BFC8B4"), "hedge": Color("#86C07A"), "leaf": Color("#A9D79C"),
	"on_hedge": Color("#142016"), "guide": Color("#566655"), "soil": Color("#212B23"),
	"wheat": Color("#C9962F"), "wheat_mark": Color("#5A3D08"),
	"flax": Color("#5B8DB8"), "flax_mark": Color("#12304A"),
	"rust": Color("#F39468"), "on_rust": Color("#2A1006"), "shade": Color(0.02, 0.04, 0.02, 0.66),
}
const LOOKS := ["auto", "day", "dusk"]

const NAMES := {"gentle": "Wren", "steady": "Bram", "sharp": "Maud"}

## The store pages, opened from the menu.
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/long-acre/"

## Each line is cleared by the action it teaches.
const COACH := [
	"Tap between two posts to plant a hedge.",
	"Close a fourth side to sow the field.",
	"Closed one? Plant again.",
]


static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
