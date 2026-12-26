extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.
## The board is lacquer in both looks; the page around it changes between day and dusk.

const DAY := {
	"ground": Color("#F1ECE4"), "panel": Color("#E2DACE"), "ink": Color("#241A1E"),
	"soft": Color("#5C4B4B"), "leaf": Color("#2C5A3C"), "on_leaf": Color("#F6FBF3"),
	"guide": Color("#B7A79A"), "lacquer": Color("#CE6230"), "lacquer_edge": Color("#7E2F12"),
	"line": Color("#3F1608"), "black": Color("#1A1517"), "black_mark": Color("#EADFD6"),
	"shell": Color("#FBF5EA"), "shell_mark": Color("#5A3A2A"), "breath": Color("#FFF7E8"),
	"on_breath": Color("#3A1507"), "wood": Color("#6B4A36"), "lid": Color("#C9A67E"),
	"shade": Color(0.0, 0.0, 0.0, 0.58),
}
const DUSK := {
	"ground": Color("#1D1621"), "panel": Color("#2B2230"), "ink": Color("#F6EEE6"),
	"soft": Color("#C9B9B6"), "leaf": Color("#9CCB9F"), "on_leaf": Color("#12200F"),
	"guide": Color("#5A4B5E"), "lacquer": Color("#B9552A"), "lacquer_edge": Color("#4C1B0B"),
	"line": Color("#2E0F05"), "black": Color("#120E10"), "black_mark": Color("#EADFD6"),
	"shell": Color("#F4EDE0"), "shell_mark": Color("#5A3A2A"), "breath": Color("#FFF3DD"),
	"on_breath": Color("#3A1507"), "wood": Color("#3B2C27"), "lid": Color("#5E4A3C"),
	"shade": Color(0.0, 0.0, 0.0, 0.70),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/persimmon-go/"

## The three computer players. Names are not translated.
const NAMES := {"gentle": "Nell", "steady": "Otis", "sharp": "Ines"}
const HEADS := [0, 2, 3, 4]
## Column letters skip I, as on a Go board.
const COLUMNS := "ABCDEFGHJ"
## First steps are solved this many times before the game is offered.
const FIRST_STEPS_FOR_NELL := 3

## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
