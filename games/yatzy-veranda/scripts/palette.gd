## Shared tokens and copy for Yatzy Veranda (DESIGN.md §Visual system). Data only.
extends RefCounted

const LINEN := Color("#FAF4E8")
const CARD := Color("#F3E1C4")
const CARD_ALT := Color("#E9DCC6")
const INK := Color("#2A2522")
const TERRACOTTA := Color("#B4532A")
const TERRA_DEEP := Color("#A34A24")
const SAGE := Color("#4E6B4A")
const PENCIL := Color("#6B625B")
const WHITE := Color("#FFFFFF")
const SUN := Color("#F2C14E")
const SUN_DEEP := Color("#C98A1E")
const TRAY := Color("#7A4E2E")
const TRAY_EDGE := Color("#4F3019")
const IVORY := Color("#FFFBF2")
const DIE_EDGE := Color(0.165, 0.145, 0.133, 0.28)
const SHADOW := Color(0.16, 0.10, 0.06, 0.22)
const GRAIN := Color("#8A6A45")

const FONT_DISPLAY := "res://fonts/Fraunces-Variable.ttf"
const FONT_UI := "res://fonts/Nunito-Variable.ttf"

const MAREN_NAME := "Maren"
const COACH := [
	"Tap Roll.",
	"Tap dice to keep them, then roll the rest — up to three rolls.",
	"Tap a box on the card to score this roll.",
]
const HOW_TO := "Roll five dice up to three times a turn. Tap a die to keep it, tap again to release it. After any roll, tap an empty box on the card to score this roll; the grey number shows what that box would give now. Every box is filled once, and a zero is allowed. Classic has 13 boxes: the upper six faces earn 35 when they reach 63, and the Yatzy box is 50. Five alike after a Yatzy of 50 earns 100 more and must go in the matching upper box while that is empty; after that it counts as a joker for the lower boxes. Nordic has 15 boxes: the upper bonus is 50, and there is no extra-Yatzy bonus."
const FOOTER := "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."
const STYLE_NAMES := ["Classic", "Nordic"]
const MODE_NAMES := ["Solo", "Against Maren", "Pass and play"]

const MODE_SOLO := 0
const MODE_MAREN := 1
const MODE_PASS := 2
const MAX_NAME := 12
