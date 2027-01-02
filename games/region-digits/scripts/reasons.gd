extends RefCounted
## Says in words why a hint holds. Each step has a letter,
## which its squares carry on the panel. Every step is told: a proof with a gap is none.

const I18n = preload("res://scripts/i18n.gd")
const Logic = preload("res://scripts/logic.gd")
const Bench = preload("res://scripts/bench.gd")


static func of(step: Dictionary) -> String:
	if step["kind"] == "mistake":
		return I18n.t("This digit does not fit the panel's one answer.")
	var out: Array[String] = []
	for g in Bench.proof(step):
		var digits := ", ".join(PackedStringArray(Logic.digits_of(g["mask"])))
		if g["kind"] == "pair":
			out.append(I18n.t("%s: these two squares of one piece must share %s. A square that sees both can hold neither.") % [g["letter"], digits])
		elif g["squares"].size() == 1:
			out.append(I18n.t("%s: this square must be %s. Squares that touch it cannot be %s.") % [g["letter"], digits, digits])
		else:
			out.append(I18n.t("%s: one piece has room for its %s only in these squares. A square that touches them all cannot be %s.") % [g["letter"], digits, digits])
	if step["kind"] == "only_digit":
		out.append(I18n.t("Only %d is left for the framed square: every other digit is ruled out.") % int(step["digit"]))
	else:
		out.append(I18n.t("The framed square is the only place left for %d in its piece.") % int(step["digit"]))
	return "\n\n".join(out)
