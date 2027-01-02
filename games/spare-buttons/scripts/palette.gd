extends RefCounted
## The tailor's table (DESIGN.md › Looks).

const CLOTH := Color("#1E3450")
const CLOTH_DARK := Color("#162740")
const LINEN := Color("#E9E1CF")
const LINEN_LINE := Color("#CFC4AA")
const CHALK := Color("#F7F3E8")
const CHALK_SOFT := Color("#C9D3E2")
const THREAD := Color("#B4342F")
const BRASS := Color("#C9A24B")
const INK := Color("#1B2433")
const SHEET := Color("#F3EEE1")
const SHEET_SOFT := Color("#4A5468")

## One per kind, in the order of button_art.gd. Lightness differs as well as hue.
const BUTTONS: Array[Color] = [
	Color("#D5544A"),  # coral round
	Color("#2F63B0"),  # cobalt square
	Color("#3E8F5C"),  # green flower
	Color("#E3AC22"),  # mustard hexagon
	Color("#86509E"),  # plum toggle
	Color("#39404C"),  # charcoal triangle
	Color("#E88CA6"),  # rose heart
]

## Names used aloud and in the key, as English keys of the language table.
const NAMES: Array[String] = [
	"coral round", "cobalt square", "green flower", "mustard hexagon", "plum toggle", "charcoal triangle", "rose heart",
]
