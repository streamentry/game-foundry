extends RefCounted
## Ripples colours (DESIGN.md). Every text colour is listed with the background it
## sits on in TEXT_PAIRS; tests/test_contrast.gd requires each pair >= 4.5:1.

## Clay direction: the ground is terracotta-tinted paper; ink, the mood colours
## and the well keep their semantic roles.
const PAPER: Color = Color("#F2E2D4")
const GROUND: Color = Color("#E7D2C1")
const LINE: Color = Color("#B89A86")
const INK: Color = Color("#1F2A30")
const WELL: Color = Color("#3B4F56")
const CALM: Color = Color("#2A6F61")
const IRRITATED: Color = Color("#8A5A08")
const UPSET: Color = Color("#A8402A")
const FACE: Color = Color("#FBF3EC")
const HOVER: Color = Color("#F0DFD0")
const PRESSED: Color = Color("#E2C9B6")
const DISABLED_FACE: Color = Color("#E6D6CA")
const DISABLED_INK: Color = Color("#4B575D")
const PANEL: Color = Color("#FFF8F3")
const TRACK: Color = Color("#E3CDBE")
const GRABBER: Color = Color("#8F7566")
## Non-text decoration: drop shadows (ink at 20%) and the dialog dim layer.
const SHADOW: Color = Color(INK, 0.2)
const SCRIM: Color = Color(INK, 0.4)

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
