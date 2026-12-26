extends RefCounted
## Every sentence the play screen says, built from the state. Short, concrete, never "wrong".
## Plain functions; `host` is main.gd. See DESIGN.md › Copy voice.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Palette = preload("res://scripts/palette.gd")
const Problems = preload("res://scripts/problems.gd")


## Why a point refused: the reason is given in the tray at once.
static func refusal(why: String) -> String:
	match why:
		"taken":
			return I18n.t("That point is taken.")
		"breath":
			return I18n.t("That point has no breath.")
		"repeat":
			return I18n.t("That would repeat an earlier position. Try another point.")
		"counting":
			return I18n.t("Counting now. Count, or play on.")
		"range":
			return I18n.t("Tap where two lines cross.")
	return I18n.t("Tap a point.")


## The sentence for a ghost stone: its breaths, and the stones it would take.
static func ghost_line(st: Dictionary, p: int, why: String) -> String:
	if why != "":
		return refusal(why)
	var pv: Dictionary = R.preview(st, p)
	var takes: int = pv["takes"].size()
	var breaths: int = pv["breaths"].size()
	var breath_part := I18n.t("%d breath. Tap again to place.") % breaths if breaths == 1 else I18n.t("%d breaths. Tap again to place.") % breaths
	if takes == 0:
		return breath_part
	if takes == 1:
		return I18n.t("Takes one stone.") + " " + breath_part
	return I18n.t("Takes %d stones.") % takes + " " + breath_part


## The one line under the board: what is happening and what to do next.
static func status(host) -> String:
	if host.warn != "":
		return host.warn
	if host.note != "":
		return host.note
	if host.counted:
		return I18n.t("Counted. See the result, or look at the board.")
	if host.busy == "hint":
		return I18n.t("Looking for a good move.")
	if host.busy == "count":
		return I18n.t("Looking for stones that cannot be saved.")
	if host.counting_now():
		if host.dead.is_empty():
			return I18n.t("All stones stay. Tap a group that cannot be saved.")
		return I18n.t("Stones with a cross are taken off. Tap a group to change it.")
	if host.hint_point >= 0 and host.ghost < 0:
		return I18n.t("Try the dashed ring. Tap ? for the reason.")
	if host.in_position():
		return position_line(host)
	if host.computer_thinking():
		return I18n.t("%s is thinking.") % host.opponent()
	if host.computer_passed():
		return I18n.t("%s passes. Pass too to count, or play on.") % host.opponent()
	if host.ghost >= 0:
		return ghost_line(host.st, host.ghost, "")
	if host.data["two"]:
		return I18n.t("%s to play. Tap a point.") % host.side_name(host.st["turn"])
	return I18n.t("Your turn. Tap a point to place a stone.")


static func position_line(host) -> String:
	if host.position_solved:
		return I18n.t("Solved. Next, or look at the board.")
	if host.warn != "":
		return host.warn
	if host.ghost >= 0:
		return ghost_line(host.st, host.ghost, "")
	return goal(host.pos_index)


## The promise of each chapter in a few words.
static func goal(i: int) -> String:
	if i == 0:
		return I18n.t("White has one breath left. Take it.")
	match Problems.chapter_of(i):
		0:
			return I18n.t("Take the marked stones with one move.")
		1:
			return I18n.t("Take the marked stones by your second move.")
		2:
			return I18n.t("Save the marked stones.")
		3:
			return I18n.t("Take the marked stones by your third move.")
		4:
			return I18n.t("Make the marked stones safe for good.")
	return I18n.t("Stop the marked white stones from being saved.")


## The first sentence after a wrong move: what the answer shows. The reply is already on the board.
## `yours`: the marked stones are black, so "taken" is about them; otherwise white took other stones.
static func why_failed(kind: String, breaths: int, yours: bool) -> String:
	match kind:
		"out":
			return I18n.t("White now has %d breaths and gets away.") % breaths if breaths > 1 else I18n.t("White gets away in time.")
		"taken":
			return I18n.t("White takes the marked stones.") if yours else I18n.t("White takes a stone first and gets away.")
		"dead":
			return I18n.t("The marked stones cannot be saved from there.")
	return I18n.t("The marked stones stay alive.")


## The hint's kind in a sentence.
static func hint_kind(kind: String) -> String:
	match kind:
		"take":
			return I18n.t("This move takes stones now.")
		"save":
			return I18n.t("Your group was down to one breath. This gives it three or more.")
		"press":
			return I18n.t("It leaves a group of the other side with one breath.")
		"pass":
			return I18n.t("Nothing useful is left to play, so pass.")
	return I18n.t("Looking ahead, the computer found nothing better.")


## The "Why?" line for the last hint. The board shows the point, so the sentence does not name it.
static func hint_why(_host, h: Dictionary) -> String:
	return hint_kind(h["kind"])


static func result_title(host) -> String:
	var w: int = host.winner()
	if host.data["two"]:
		return I18n.t("%s wins") % host.side_name(w)
	if w == host.me:
		return I18n.t("You win")
	return I18n.t("%s wins") % host.opponent()


## How the score is made up: stones and surrounded points, and the komi for white.
static func score_line(count: Dictionary, side: int, head: int) -> String:
	var stones: int = count["stones"][side]
	var surrounded: int = count["surrounded"][side]
	if side == 0:
		return I18n.t("%d stones and %d surrounded") % [stones, surrounded]
	return I18n.t("%d stones and %d surrounded, plus %s komi") % [stones, surrounded, _komi(head)]


static func _komi(head: int) -> String:
	return I18n.one_decimal(R.komi(head))


static func margin_line(margin: float) -> String:
	return I18n.one_decimal(margin)


static func reason(host) -> String:
	return I18n.t("Area count. White has %s points for going second.") % _komi(host.st["head"])
