extends RefCounted
## Display-only line breaks for tile names and tier marks. Tile ids, rules,
## recipes and saves are unchanged. Every line is drawn as its own Label with
## autowrap off, so the engine never breaks a word. The breaks are hand-chosen:
## a hyphen marks a split inside a word, and a space marks a word boundary.
## "normal" is used at 100% text; "large" at 125% and 150% (the widest case, so
## it fits 125% too). Each line fits a 4-column board cell on a 414 pt canvas
## (tests/test_labels.gd measures this with the real font).

const MAX_LINES: int = 3
const NORMAL: int = 0
const LARGE: int = 1

const LINES: Dictionary = {
	"setup": {"normal": ["Setup"], "large": ["Setup"]},
	"payoff": {"normal": ["Payoff"], "large": ["Payoff"]},
	"hero": {"normal": ["Hero"], "large": ["Hero"]},
	"flaw": {"normal": ["Flaw"], "large": ["Flaw"]},
	"chase": {"normal": ["Chase"], "large": ["Chase"]},
	"explosion": {"normal": ["Explosion"], "large": ["Explo-", "sion"]},
	"romance": {"normal": ["Romance"], "large": ["Ro-", "man-", "ce"]},
	"rival": {"normal": ["Rival"], "large": ["Rival"]},
	"mystery": {"normal": ["Mystery"], "large": ["Mys-", "tery"]},
	"clue": {"normal": ["Clue"], "large": ["Clue"]},
	"montage": {"normal": ["Montage"], "large": ["Mon-", "tage"]},
	"plot_twist": {"normal": ["Plot", "Twist"], "large": ["Plot", "Twist"]},
	"character_arc": {"normal": ["Character", "Arc"], "large": ["Char-", "acter", "Arc"]},
	"set_piece": {"normal": ["Set", "Piece"], "large": ["Set", "Piece"]},
	"love_triangle": {"normal": ["Love", "Triangle"], "large": ["Love", "Tri-", "angle"]},
	"reveal": {"normal": ["Reveal"], "large": ["Reveal"]},
	"mind_bender": {"normal": ["Mind-", "Bender"], "large": ["Mind-", "Ben-", "der"]},
	"heartbreaker": {"normal": ["Heart-", "breaker"], "large": ["Heart-", "break-", "er"]},
	"showdown": {"normal": ["Show-", "down"], "large": ["Show-", "down"]},
	"cliffhanger": {"normal": ["Cliff-", "hanger"], "large": ["Cliff-", "han-", "ger"]},
	"cult_classic": {"normal": ["Cult", "Classic"], "large": ["Cult", "Clas-", "sic"]},
	"blockbuster": {"normal": ["Block-", "buster"], "large": ["Block-", "buster"]},
	"masterpiece": {"normal": ["Master-", "piece"], "large": ["Mas-", "ter-", "piece"]},
	"empty": {"normal": ["Empty"], "large": ["Empty"]},
}


## Lines for a tile id (or "empty"). large is true at 125% and 150% text.
static func lines_for(id: String, large: bool) -> Array:
	var key: String = id if id != "" else "empty"
	var entry: Dictionary = LINES.get(key, {})
	return (entry.get("large" if large else "normal", ["?"]) as Array).duplicate()


## Most name lines any tile needs at this size (the cell row count is fixed by it).
static func max_name_lines(large: bool) -> int:
	var most: int = 0
	for id in LINES.keys():
		most = maxi(most, lines_for(str(id), large).size())
	return most


## Tier mark lines: glyph and tier on one line at 100%, split at 125% and 150%.
static func mark_lines(glyph: String, tier: int, large: bool) -> Array:
	if large:
		return [glyph, "Tier %d" % tier]
	return ["%s Tier %d" % [glyph, tier]]
