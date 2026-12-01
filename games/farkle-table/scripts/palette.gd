## Shared tokens and copy for Farkle Table (DESIGN.md §Visual system). Data only, plus one formatter.
extends RefCounted

const FELT := Color("#1F4A3A")
const FELT_DEEP := Color("#163829")
const WALNUT := Color("#5B3B26")
const WALNUT_DARK := Color("#3A2416")
const IVORY := Color("#FFF8EA")
const PIP := Color("#1E2B26")
const BRASS := Color("#D8B26A")
const BRASS_EDGE := Color("#8F6E2E")
const CHALK := Color("#E9DFC8")
const EMBER := Color("#E0866A")
const EMBER_PLATE := Color("#0F2019")
const SHADOW := Color(0, 0, 0, 0.35)

const FONT_DISPLAY := "res://fonts/Alegreya-Variable.ttf"
const FONT_UI := "res://fonts/Figtree-Variable.ttf"
const WORDS := ["", "one", "two", "three", "four", "five", "six"]
const OPPONENTS := ["Careful Cora", "Steady Sam", "Bold Ben"]
const TEMPERAMENTS := ["Banks early", "Balanced risk", "Rolls on for more"]
const REST_FACES := [5, 2, 6, 3, 1, 4]
const JITTER := [Vector2(-6, 4), Vector2(5, -5), Vector2(-2, -7), Vector2(7, 6), Vector2(-8, -2), Vector2(4, 3)]
const COACH := [
	"Roll the six dice.",
	"Tap scoring dice to set them aside — ones are 100, fives are 50.",
	"Roll the rest to push your luck, or Bank to keep this turn's points.",
]
const HOW_TO := "Roll six dice. Tap the scoring dice to set them aside: a single 1 is 100 and a single 5 is 50. Three of a kind is the face × 100, and three ones are 1,000. Four, five and six of a kind double, triple and quadruple the triple value. A straight or three pairs is 1,500. Roll the dice you have left to push your luck, or bank the turn's points. A roll with no scoring dice is a farkle: this turn's unbanked points are lost. Hot dice: when all six dice score, you roll six again. First to the target wins."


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
