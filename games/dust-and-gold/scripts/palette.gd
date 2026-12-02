extends RefCounted
## Dust & Gold design system: ochre sand ground, umber ink, gold as the accent.
## UI colours from DESIGN.md, plus every text colour on every background it appears on.
## tests/test_contrast.gd checks each pair against WCAG 4.5:1. Garden colour sets are below
## and are read by palettes.gd.

## Ground and ink.
const PAPER: Color = Color("#EDE1C6")
const INK: Color = Color("#2A2218")
## Buttons are a lighter sand than the ground, with 1 px umber hairlines.
const BUTTON_FILL: Color = Color("#F7EFDC")
const BUTTON_HOVER: Color = Color("#EFE4CB")
const BUTTON_PRESSED: Color = Color("#DCCBA3")
const BUTTON_DISABLED: Color = Color("#DDD3BC")
const DISABLED_INK: Color = Color("#5E5443")
## Text-safe deep gold for focus rings and scroll grabbers.
const FOCUS_RING: Color = Color("#8A6512")
const EDGE: Color = Color("#5A4A34")
## Bright decorative gold: revealed seams and icon art only, never text.
const GOLD_BRIGHT: Color = Color("#D4A93A")

## Garden colour sets (see palettes.gd). Each set keeps its roles distinct by shape as well.
const SAND_PLOT: Color = Color("#F6EEDB")
const SAND_DUST: Color = Color("#8A8478")
const SAND_STONE: Color = Color("#6E6257")
const SAND_REED: Color = Color("#4A7040")
const SAND_POOL: Color = Color("#2F5F78")
const MOSS_PLOT: Color = Color("#D5DEC3")
const MOSS_DUST: Color = Color("#8C8A7E")
const MOSS_STONE: Color = Color("#5B5346")
const MOSS_REED: Color = Color("#3E6B35")
const MOSS_POOL: Color = Color("#2D5B6E")
const KOI_PLOT: Color = Color("#F0D9C4")
const KOI_DUST: Color = Color("#8A8078")
const KOI_STONE: Color = Color("#7A5A1E")
const KOI_REED: Color = Color("#A2472B")
const KOI_POOL: Color = Color("#2E5B73")
const MOON_PLOT: Color = Color("#D3D9E4")
const MOON_DUST: Color = Color("#7B7F8A")
const MOON_STONE: Color = Color("#4B4F5C")
const MOON_REED: Color = Color("#3F6A5E")
const MOON_POOL: Color = Color("#2B4A7A")

## [text colour, background colour, where it is used]. Every text colour the game draws.
const TEXT_PAIRS: Array = [
	[INK, PAPER, "labels, title and status on paper"],
	[INK, BUTTON_FILL, "button text, normal"],
	[INK, BUTTON_HOVER, "button text, hover"],
	[INK, BUTTON_PRESSED, "button text, pressed"],
	[INK, BUTTON_FILL, "button text, focus"],
	[DISABLED_INK, BUTTON_DISABLED, "button text, disabled"],
	[INK, SAND_PLOT, "board captions on Sand plot"],
	[INK, MOSS_PLOT, "board captions on Moss plot"],
	[INK, KOI_PLOT, "board captions on Koi plot"],
	[INK, MOON_PLOT, "board captions on Moon plot"],
]

## Strong contrast mode (7:1, WCAG AAA for normal text). Disabled button text becomes full ink
## on the disabled fill, and the pass card's paper text sits on ink. Every pair is checked by
## tests/test_strong_contrast.gd.
const STRONG_TEXT_PAIRS: Array = [
	[INK, PAPER, "labels, title and status on paper"],
	[INK, BUTTON_FILL, "button text, normal and focus"],
	[INK, BUTTON_HOVER, "button text, hover"],
	[INK, BUTTON_PRESSED, "button text, pressed"],
	[INK, BUTTON_DISABLED, "button text, disabled"],
	[INK, SAND_PLOT, "board captions on Sand plot"],
	[INK, MOSS_PLOT, "board captions on Moss plot"],
	[INK, KOI_PLOT, "board captions on Koi plot"],
	[INK, MOON_PLOT, "board captions on Moon plot"],
	[PAPER, INK, "seam card text on ink"],
]
