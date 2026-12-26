extends RefCounted
## The sentences of the play screen: the status line, the result and why the game ended.
## `h` is the play screen (main.gd).

const R = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")


static func result(h) -> String:
	var w := R.winner(h.st)
	if w == -1:
		return h.tr("A draw.")
	if w == 0 and not h.data["two"]:
		return h.tr("You win.")
	return h.tr("%s wins.") % h.side_name(w)


## Why the game ended, in one sentence.
static func reason(h) -> String:
	var loser := 1 - R.winner(h.st)
	var you: bool = loser == 0 and not h.data["two"]
	match h.st["reason"]:
		"few":
			return h.tr("You have fewer than three stones.") if you else h.tr("%s has fewer than three stones.") % h.side_name(loser)
		"blocked":
			return h.tr("None of your stones can move.") if you else h.tr("%s cannot move a stone.") % h.side_name(loser)
		"repeat":
			return h.tr("The same position came up three times.")
		"quiet":
			return h.tr("100 moves went by without a mill.")
	return ""


static func _coach_line(h) -> String:
	var bits := int(h.data["coach"])
	var side: int = h.st["turn"]
	match R.phase(h.st, side):
		"place":
			if bits & Palette.COACH_BITS["place"] == 0:
				return Palette.COACH["place"]
			if bits & Palette.COACH_BITS["mill"] == 0 and h.st["by"].count(side) >= 2:
				return Palette.COACH["mill"]
		"move":
			if bits & Palette.COACH_BITS["move"] == 0:
				return Palette.COACH["move"]
		"fly":
			if bits & Palette.COACH_BITS["fly"] == 0:
				return Palette.COACH["fly"]
	return ""


static func status(h) -> String:
	if h.problems.active():
		return h.problems.line()
	if R.is_over(h.st):
		return result(h)
	if h.busy != "" and h.warn != "":
		return h.warn  # a tap during the computer's turn is answered at once
	match h.busy:
		"think":
			return h.tr("%s is thinking.") % h.opponent()
		"show":
			return h.tr("%s plays.") % h.opponent()
		"again":
			return h.tr("The last turn again.")
	if h.warn != "":
		return h.warn
	if not h.hint_steps.is_empty():
		return h.tr("Try the dashed orange mark. Tap ? for why.")
	if h.st["taking"]:
		return h.tr("Mill! Take a stone with a dashed ring.")
	if h.took_note:
		return h.tr("%s closed a mill and took a stone.") % h.opponent()
	var coach := _coach_line(h)
	if coach != "":
		return h.tr(coach)
	if h.data["two"]:
		return h.tr("%s to play.") % h.side_name(h.st["turn"])
	match R.phase(h.st, h.st["turn"]):
		"place":
			return h.tr("Your turn. Place a stone.")
		"fly":
			return h.tr("Your turn. Fly a stone to any point.")
	return h.tr("Your turn. Move a stone.")


## Records what the coach has taught: a placing, a move, a flight and a mill.
static func mark_coach(h, code: int, flew: bool, mill: bool) -> void:
	var bits := int(h.data["coach"])
	match R.kind(code):
		"place":
			bits |= Palette.COACH_BITS["place"]
		"move":
			bits |= Palette.COACH_BITS["fly"] if flew else Palette.COACH_BITS["move"]
	if mill:
		bits |= Palette.COACH_BITS["mill"]
	h.data["coach"] = bits


## Why the computer's hint is the move it is, in one sentence.
static func hint_why(h, kind: String) -> String:
	match kind:
		"mill":
			return h.tr("It closes a mill, so you take a stone.")
		"block":
			return h.tr("It blocks a mill the other side could close on its next turn.")
		"pair":
			return h.tr("It puts two of your stones on a line whose third point is empty.")
		"take_pair":
			return h.tr("It breaks up two stones that were one short of a mill.")
		"take":
			return h.tr("Looking ahead, the computer found no better stone to take.")
	return h.tr("Looking ahead, the computer found nothing better.")
