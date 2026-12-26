extends RefCounted
## The words behind a hint: a card's name, and why the lit move is a good one.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]


static func card_name(c: int) -> String:
	var rn: String = I18n.t(R.RANK_WORD[R.rank(c)]) if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
	return I18n.t("%s of %s") % [rn, I18n.t(SUIT_WORD[R.suit(c)])]


## wins: the move is on a line that clears the table.
static func why(st: Dictionary, m: Dictionary, wins: bool) -> String:
	var text := _move(st, m, wins)
	return text + " " + I18n.t("This move is part of a way to win.") if wins else text


static func _move(st: Dictionary, m: Dictionary, wins: bool) -> String:
	if m["t"] == "draw":
		if wins and R.best_play(st) >= 0:
			return I18n.t("No play from here clears the table, so turn the stock first.")
		return I18n.t("Nothing open fits the pile card, so turn the next card from the stock.")
	var names := [card_name(st["tab"][m["i"]]), card_name(R.top(st))]
	match R.uncovers(st, m["i"]):
		0:
			return I18n.t("The %s is next to the %s and keeps the pile going.") % names
		1:
			return I18n.t("The %s is next to the %s and turns one card face up.") % names
	return I18n.t("The %s is next to the %s and turns two cards face up.") % names
