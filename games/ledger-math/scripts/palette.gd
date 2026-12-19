## Tokens and copy for Ledger: Math Crossword (DESIGN.md §Visual system). Data only,
## plus one formatter. Each token keeps the contrast ratio recorded in DESIGN.md.
extends RefCounted

const PAPER := Color("#F4F1E4")
const SHEET := Color("#FFFDF6")
const NAVY := Color("#1F2A44")
const LEDGER := Color("#2F6B4F")
const GREY_INK := Color("#5A6272")
const RED_INK := Color("#9E2B25")
const LAMP := Color("#E3D9A8")
## Hairline cell rules (LEDGER at half strength) and the faint page ruling on PAPER.
const RULE := Color(0.184, 0.42, 0.31, 0.55)
const RULE_FAINT := Color(0.184, 0.42, 0.31, 0.12)
const HATCH := Color(0.122, 0.165, 0.267, 0.30)
const SHADOW := Color(0.122, 0.165, 0.267, 0.16)
const STRIKE := Color(0.122, 0.165, 0.267, 0.85)

const FONT_SERIF := "res://fonts/IBMPlexSerif-Regular.ttf"
const FONT_SERIF_BOLD := "res://fonts/IBMPlexSerif-Bold.ttf"
const FONT_UI := "res://fonts/Figtree-Variable.ttf"

const DIFFICULTY_NAMES := ["Gentle", "Standard", "Tough"]
const OP_TEXT := {"+": "+", "-": "−", "*": "×", "/": "÷"}
const OP_WORD := {"+": "plus", "-": "minus", "*": "times", "/": "divided by"}
const POSITION_WORD := ["first", "second", "third", "fourth"]
const MONTHS := ["January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December"]
const COUNT_WORDS := ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]

const COACH := [
	"Tap an empty square.",
	"Now tap a number from the tray to write it in.",
	"Each row and column must add up. Tap a number you wrote to take it back.",
]
const HOW_TO := "Each row and each column is one line of arithmetic. Fill every empty square with a tray number so that every line works out as printed. Tap an empty square, then a tray number. Tap a written number to take it back. Check marks any finished line that does not balance. Hint writes one correct number and marks that the page had help. Multiplication and division come before addition and subtraction."
const PRIVACY := "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."


static func fmt(n: int) -> String:
	return str(n)


static func date_title(y: int, m: int, d: int) -> String:
	return "%d %s %d" % [d, MONTHS[clampi(m - 1, 0, 11)], y]
