## Shared tokens and copy for Mancala Shore (DESIGN.md §Visual system). Data only, plus one formatter.
extends RefCounted

const TIDE := Color("#1D5C63")
const TIDE_DEEP := Color("#14454B")
const SHELL := Color("#F6EEDC")
const FOAM := Color("#CFE6E2")
const DRIFTWOOD := Color("#C9A77C")
const DRIFTWOOD_EDGE := Color("#7D5C3A")
const SAND := Color("#E7D3AE")
const SAND_EDGE := Color("#B89766")
const BARK := Color("#2B1E14")
const SUN := Color("#F2C66D")
const SHADOW := Color(0, 0, 0, 0.35)
const HOLE_SHADE := Color(0.16, 0.09, 0.04, 0.28)

## Sea-glass stone tints, chosen by index so a pit's stones look varied but stable.
const GLASS := [Color("#7FB7A8"), Color("#9DC7D6"), Color("#D9C27E"), Color("#B9D8A0"), Color("#C6A8C9")]

const FONT_DISPLAY := "res://fonts/Lora-Variable.ttf"
const FONT_UI := "res://fonts/Manrope-Variable.ttf"

const COACH := [
	"Tap one of your pits along the bottom.",
	"Stones drop one by one to the right. Land in your store to go again.",
	"Land in an empty pit on your side to capture the stones across.",
]
const HOW_TO := "Each side has six pits and a store. Tap one of your pits to lift its stones, then they drop one by one to the right, into your store and onward across the shore, skipping your opponent's store. Land your last stone in your store to go again. Land it alone in an empty pit on your side and the stones opposite are yours too. When one side's pits are empty, the other side's remaining stones go to its owner. Most stones in the store wins. With the landing preview on, the first tap shows where the last stone lands and the second tap sows. Two players can share one phone: choose Two players in the Menu; Player 1 sows from the bottom row and Player 2 from the top."
const PRIVACY := "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."


static func fmt(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out


static func stones_word(n: int) -> String:
	return "%s stone%s" % [fmt(n), "" if n == 1 else "s"]
