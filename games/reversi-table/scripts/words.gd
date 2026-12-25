extends RefCounted
## What the play screen says, in the player's language: status line, pass and result sentences,
## plaque names and the spoken name of every square. Reads main.gd's state through `g`.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const T = preload("res://scripts/i18n.gd")
const BoardView = preload("res://scripts/board.gd")
const DiscView = preload("res://scripts/disc.gd")


static func side(value: int) -> String:
	return T.t("Ink") if value == R.INK else T.t("Bone")


static func pass_note(passer: int, two: bool, level: int) -> String:
	if two:
		return T.t(P.PASS_TWO) % [side(passer), side(-passer)]
	return T.t(P.PASS_COMPUTER if passer == R.BONE else P.PASS_YOU) % P.name_of(level)


static func corner_note(by_player: bool, two: bool, mover: int, level: int) -> String:
	if two:
		return T.t("%s took the corner.") % side(mover)
	return T.t(P.CORNER_YOU) if by_player else T.t(P.CORNER_COMPUTER) % P.name_of(level)


static func result_line(g) -> String:
	var ink := R.count(g.board, R.INK)
	var bone := R.count(g.board, R.BONE)
	var score := "%d–%d" % [maxi(ink, bone), mini(ink, bone)]
	if ink == bone:
		return T.t("A draw, %s.") % score
	if g.two_player:
		return T.t("%s won %s.") % [side(R.INK if ink > bone else R.BONE), score]
	return T.t("You won %s.") % score if ink > bone else T.t("%s won %s.") % [P.name_of(g.opponent), score]


## Several moves in a row by the other side, said plainly: the moment other apps leave unexplained.
static func chain_line(g) -> String:
	var count: int = BoardView.last_turn(g.history).size()
	if count < 2 or g.over:
		return ""
	if g.two_player:
		return T.t(P.CHAIN_TWO) % [side(g.to_move), side(-g.to_move), count]
	return T.t(P.CHAIN) % [P.name_of(g.opponent), count] if g.to_move == R.INK else ""


static func status(g) -> String:
	if g.over:
		return result_line(g)
	if g.ai_wait:
		# While the other side plays on after your pass, the reason stays in view.
		return g.note if g.banner_on and g.note != "" else T.t(P.THINKING) % P.name_of(g.opponent)
	if g.note != "":
		return g.note
	var chain := chain_line(g)
	if chain != "":
		return chain
	if g.coach_showing():
		return T.t(P.COACH[g.coach_step])
	return T.t(P.TURN) % side(g.to_move) if g.two_player else T.t(P.YOUR_MOVE)


static func spoken_square(i: int, v: int, flips: int, last: bool, hint: bool, number: int) -> String:
	var parts: Array = [T.t("Row %d, column %d") % [i / 8 + 1, i % 8 + 1]]
	parts.append(T.t("empty") if v == 0 else side(v))
	if flips > 0:
		parts.append(T.t("legal move, turns %d") % flips)
	if P.CORNERS.has(i):
		parts.append(T.t("corner"))
	if last:
		parts.append(T.t("last move"))
	if hint:
		parts.append(T.t("hint"))
	if number > 0:
		parts.append(T.t("move %d of the last turn") % number)
	return ", ".join(parts)


static func fill_plaques(g) -> void:
	var opp: String = T.t("Player 2") if g.two_player else P.name_of(g.opponent)
	var you: String = T.t("Player 1") if g.two_player else T.t("You")
	var opp_sub: String = side(R.BONE) if g.two_player else T.t(P.TEMPERAMENTS[clampi(g.opponent, 0, 2)])
	DiscView.fill_plaque(g.you_plaque, you, side(R.INK), R.count(g.board, R.INK), R.INK, g.to_move == R.INK, not g.compact)
	DiscView.fill_plaque(g.opp_plaque, opp, opp_sub, R.count(g.board, R.BONE), R.BONE, g.to_move == R.BONE, not g.compact)
