## Shared tokens and copy for Reversi Table (DESIGN.md §Visual system, §Copy). Data only.
extends RefCounted

const WALNUT := Color("#2E2420")
const WALNUT_DEEP := Color("#241C19")
const BONE := Color("#F3EEE2")
const SMOKE := Color("#CBBFAE")
const FELT := Color("#35695A")
const FELT_LINE := Color("#234A3F")
const INK := Color("#16181D")
const INK_DIMPLE := Color("#0B0D11")
const PERSIMMON := Color("#E8814A")
const LAMP := Color("#F5D36B")
const EDGE := Color("#5B4A40")
const SWITCH_OFF := Color("#5E4D43")
const SHADOW := Color(0, 0, 0, 0.35)

const FONT_DISPLAY := "res://fonts/IBMPlexSerif-Bold.ttf"
const FONT_UI := "res://fonts/Lato-Regular.ttf"
const FONT_UI_BOLD := "res://fonts/Lato-Bold.ttf"

## Corner cells and the inward direction of each corner tick.
const CORNERS := [0, 7, 56, 63]

## Every text below is an English key; words.gd and the sheets translate it when it is shown.
const NEIGHBOURS := ["Iris", "Marek", "Odile"]
const TEMPERAMENTS := ["Gentle", "Steady", "Sharp"]
const COACH := [
	"Tap a dotted square to place a disc.",
	"Discs you trap between yours turn over.",
	"No move? The game passes for you and says so.",
]
const YOUR_MOVE := "Your move."
const THINKING := "%s is thinking…"
const TAKEN := "That square is taken."
const NO_FLIP := "Nothing to flip there."
const TURN := "%s to move."
const HINT_NEIGHBOUR := "Try the ringed square. Tap ? for why."
const HINT_TWO := "%s: try the ringed square. Tap ? for why."
const PASS_COMPUTER := "%s has no move, so you go again."
const PASS_YOU := "You have no move, so %s goes again."
const AGAIN_LINE := "The last turn of %s, again."
const AGAIN_TWO := "The last turn, again."
const PASS_TWO := "%s has no move, so %s goes again."
const CHAIN := "You had no move, so %s played %d in a row."
const CHAIN_TWO := "%s had no move, so %s played %d in a row."
const CORNER_YOU := "You took the corner."
const CORNER_COMPUTER := "%s took the corner. Fair play."
const VARIANT := "Four-disc start, passes allowed"
const NEW_GAME_CONFIRM := "Start a new game? The game in progress will not be finished."
const HOW_TO := "Ink moves first from the centre. Tap a dotted square to place a disc; every run of opponent discs it closes turns over. If the side to move has no legal move it passes, and the game says so. The game ends when neither side can move. The side with more discs wins; equal counts are a draw."
const HOW_TO_PLAIN := "Ink moves first from the centre. Tap an empty square to place a disc; every run of opponent discs it closes turns over. If the side to move has no legal move it passes, and the game says so. The game ends when neither side can move. The side with more discs wins; equal counts are a draw."
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/reversi-table/"
const NO_ADS := "No ads, no account. Plays offline. Shares anonymous usage statistics (you can switch this off)."


static func name_of(level: int) -> String:
	return NEIGHBOURS[clampi(level, 0, 2)]


static func colour(side: int) -> String:
	return "Ink" if side == 1 else "Bone"
