extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.
## The slate, its chalk grooves and the two kinds of pebble stay the same slab in both looks;
## the page around it is morning mist or night water.

const MORNING := {
	"ground": Color("#E7EDEF"), "panel": Color("#D5DFE2"), "ink": Color("#14232A"),
	"soft": Color("#3A4E57"), "reed": Color("#1C5A67"), "on_reed": Color("#F1FAFB"),
	"guide": Color("#A7B7BD"), "ripple": Color("#C9D6DA"),
	"slate": Color("#32434C"), "slate_edge": Color("#1D292F"), "slate_vein": Color("#3D5059"),
	"chalk": Color("#EEF3F1"), "chalk_soft": Color("#B4C3C7"),
	"lime": Color("#E9E3D2"), "lime_mark": Color("#665D4B"),
	"basalt": Color("#0F161A"), "basalt_mark": Color("#C9D4D8"),
	"wet": Color("#8ADAE8"), "ember": Color("#FFB454"), "on_ember": Color("#2A1800"),
	"shade": Color(0.05, 0.09, 0.11, 0.58),
}
const NIGHT := {
	"ground": Color("#10181C"), "panel": Color("#1C282E"), "ink": Color("#E9F1F3"),
	"soft": Color("#B5C5CB"), "reed": Color("#7FCEDC"), "on_reed": Color("#0A1D22"),
	"guide": Color("#485A63"), "ripple": Color("#1A262C"),
	"slate": Color("#2B3A42"), "slate_edge": Color("#070B0D"), "slate_vein": Color("#35464F"),
	"chalk": Color("#E8EFEE"), "chalk_soft": Color("#A3B4B9"),
	"lime": Color("#E4DECD"), "lime_mark": Color("#625947"),
	"basalt": Color("#0B1114"), "basalt_mark": Color("#C3CFD3"),
	"wet": Color("#7FD3E3"), "ember": Color("#FFB454"), "on_ember": Color("#2A1800"),
	"shade": Color(0.0, 0.02, 0.03, 0.7),
}
const LOOKS := ["auto", "morning", "night"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/millpond/"

## The miller's household. Names are not translated.
const NAMES := {"gentle": "Lotte", "steady": "Emil", "sharp": "Gerda"}

## First-game lines. Each is shown only until the player has done what it teaches once.
const COACH := {
	"place": "Tap a ringed point to place a stone.",
	"mill": "Three in a line makes a mill.",
	"move": "Tap a haloed stone, then a ringed point.",
	"fly": "Three stones left: they fly to any point.",
}
const COACH_BITS := {"place": 1, "mill": 2, "move": 4, "fly": 8}
const COACH_DONE := 15


static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return MORNING
