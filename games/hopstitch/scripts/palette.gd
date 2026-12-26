extends RefCounted
## Colour tokens for the two looks, the six sides, and the copy that is data.
## See DESIGN.md, Visual system.

const DAY := {
	"ground": Color("#F6E7E3"), "panel": Color("#EBD5D1"), "ink": Color("#2C1833"),
	"soft": Color("#66465F"), "guide": Color("#C3A1A6"),
	"key": Color("#6B2F63"), "on_key": Color("#FFF6EC"),
	"felt": Color("#4A2B57"), "nap": Color("#5A3868"), "hole": Color("#2A1533"),
	"eyelet": Color("#BFA3CB"), "lit": Color("#FFD873"), "on_lit": Color("#2C1833"),
	"tape": Color("#F7D98B"), "on_tape": Color("#4B3405"), "shade": Color(0.12, 0.05, 0.14, 0.55),
}
const DUSK := {
	"ground": Color("#1A111F"), "panel": Color("#2C1F35"), "ink": Color("#F7ECE6"),
	"soft": Color("#CFB8CC"), "guide": Color("#65506F"),
	"key": Color("#EDB9C6"), "on_key": Color("#2A1030"),
	"felt": Color("#3F274C"), "nap": Color("#4D335B"), "hole": Color("#160B1C"),
	"eyelet": Color("#B095BC"), "lit": Color("#FFD873"), "on_lit": Color("#2C1833"),
	"tape": Color("#C9A24C"), "on_tape": Color("#231800"), "shade": Color(0.03, 0.01, 0.04, 0.66),
}
const LOOKS := ["auto", "day", "dusk"]

## One kind of button per point of the star, clockwise from yours: face and thread.
const FACE := [Color("#FBF4E6"), Color("#E9AC3C"), Color("#FF937C"), Color("#8FCBF5"), Color("#80D39C"), Color("#CDB0F7")]
const THREAD := [Color("#7A4A3A"), Color("#5C3800"), Color("#6E1B14"), Color("#12456B"), Color("#0D4A2A"), Color("#432080")]
const NAMES := ["", "Otto", "Vera", "Tilly", "Hugo", "Ines"]
const LEVEL_NAMES := {"gentle": "Gentle", "steady": "Steady", "sharp": "Sharp"}
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/hopstitch/"

## Each line is cleared by the action it teaches.
const COACH := [
	"Tap a pearl button on the star.",
	"Tap a lit hole to see the path.",
	"Tap it again to move.",
	"Fill the point across from you.",
]


static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
