## Tokens and copy for Tangram Atelier (DESIGN.md §Visual system). Data only.
extends RefCounted

const INDIGO := Color("#23264A")
const INDIGO_LIFT := Color("#3A3E6E")
const CREAM := Color("#F3EEE2")
const NIGHT := Color("#11132B")
const HAZE := Color("#C8CBE6")
const GOLD := Color("#E9B949")
const GOLD_EDGE := Color("#7A5A16")
const SHADOW := Color(0, 0, 0, 0.35)

const FONT_DISPLAY := "res://fonts/SourceSerif4-Variable.ttf"
const FONT_UI := "res://fonts/Manrope-Variable.ttf"

## Tray order of the seven pieces. Index i is piece i in the save file and in the tray.
const TRAY := ["LT", "LT", "MT", "ST", "ST", "SQ", "PG"]
## Muted washi tones, one per tray index. Colour never carries meaning: shape does.
const WASHI := [
	Color("#C2674A"),  # persimmon
	Color("#D9A65B"),  # ochre
	Color("#7F9A6A"),  # moss
	Color("#4F8C8A"),  # teal
	Color("#8C6A9A"),  # plum
	Color("#6C7FA6"),  # slate
	Color("#C98195"),  # rose
]
## Top-left of each tray piece's bounding box, in figure units, for the two-row tray.
const TRAY_TOPLEFT := [
	Vector2(0, 0), Vector2(4.3, 0), Vector2(8.6, 0),
	Vector2(5.6, 2.8), Vector2(7.9, 2.8), Vector2(0, 2.8), Vector2(2.3, 2.8),
]
const CHAPTERS := ["Shapes", "Things", "Creatures"]
const FIGURE_COUNT := 36

const COACH := [
	"Drag a piece onto the shape.",
	"Tap a piece to turn it.",
	"When a piece fits, it settles in place.",
]
const HOW_TO := "Seven pieces make each shape: two large triangles, a medium triangle, two small triangles, a square and a parallelogram. Drag a piece onto the cream card. Tap a piece to turn it by 45 degrees; the parallelogram also flips. A piece that fits settles into place with a soft click. Every piece has to be used, and no timer runs. Hint outlines one empty place and marks the figure as made with help."

