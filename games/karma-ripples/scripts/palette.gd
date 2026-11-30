extends RefCounted
## Ripples colours (DESIGN.md). Every text colour is listed with the background it
## sits on in TEXT_PAIRS; tests/test_contrast.gd requires each pair >= 4.5:1.

const PAPER: Color = Color("#F4EFE6")
const GROUND: Color = Color("#E8DDCB")
const LINE: Color = Color("#B9AA94")
const INK: Color = Color("#1F2A30")
const WELL: Color = Color("#3B4F56")
const CALM: Color = Color("#2A6F61")
const IRRITATED: Color = Color("#8A5A08")
const UPSET: Color = Color("#A8402A")
const FACE: Color = Color("#FBF7EF")
const HOVER: Color = Color("#EDE4D2")
const PRESSED: Color = Color("#DCCDB2")
const DISABLED_FACE: Color = Color("#E4DCCD")
const DISABLED_INK: Color = Color("#4B575D")
const PANEL: Color = Color("#FFFBF3")
const TRACK: Color = Color("#E2D9C8")
const GRABBER: Color = Color("#8C7E6A")

const TEXT_PAIRS: Array = [
	[INK, PAPER, "labels, status and chain text on the page"],
	[INK, FACE, "button normal"],
	[INK, HOVER, "button hover"],
	[INK, PRESSED, "button pressed"],
	[DISABLED_INK, DISABLED_FACE, "button disabled"],
	[INK, PANEL, "overlay text and dialog buttons"],
	[PAPER, WELL, "well label on the square"],
	[PAPER, CALM, "calm villager initial on the board"],
	[PAPER, IRRITATED, "irritated villager initial on the board"],
	[PAPER, UPSET, "upset villager initial on the board"],
]
