extends RefCounted
## Puts the game into one state for store pictures and tests (tools/qa_shot.gd). Players never reach this.

const R = preload("res://scripts/rules.gd")
const Endings = preload("res://scripts/endings.gd")


## Makes the first move that loses the result.
static func _slip(g: Control, id: String) -> void:
	g.qa_open(id)
	for m in g.sess.legal_moves():
		if not Endings.keeps(g.sess.pos, m):
			g.tap_square(R.from_of(m))
			g.tap_square(R.to_of(m))
			return


static func show(g: Control, mode: String) -> void:
	g.instant = true
	g.board.instant = true
	g.coach_step = g.COACH.size()
	match mode:
		"launch":
			g.open_puzzle(0)
		"mid":
			g.qa_open("m2-03")
			g.qa_first_move()
			g.sess.hint_level = 0
			g.hint()
		"select":
			g.qa_open("fk-05")
			var m: int = g.sess.expected_move()
			g.tap_square(R.from_of(m))
		"black":
			g.qa_open("fk-03")
			g.hint()
			g.hint()
		"wrong":
			g.qa_open("m1-04")
			var legal: PackedInt32Array = g.sess.legal_moves()
			for mv in legal:
				if mv != g.sess.expected_move() and not R.is_checkmate(R.apply(g.sess.pos, mv)):
					g.tap_square(R.from_of(mv))
					g.tap_square(R.to_of(mv))
					break
		"solved":
			g.qa_open("m1-02")
			g.qa_solve()
		"fork":
			g.qa_open("fk-12")
			g.qa_solve()
		"ending":
			g.qa_open("kp-22")
			g.qa_first_move()
		"hold":
			g.qa_open("kp-39")
			g.hint()
			g.hint()
		"ending_wrong":
			_slip(g, "kp-24")
		"show":
			_slip(g, "kp-24")
			g.show_me()
		"facing":
			g.qa_open("kp-28")
			g.tap_square(R.parse_sq("c3"))
			g.tap_square(R.parse_sq("d3"))
			g.show_me()
		"ending_solved":
			g.qa_open("kp-12")
			g.qa_solve()
		"list":
			g.qa_open("m2-03")
			g.qa_solve()
			g.sheets.open_list()
		"help":
			g.qa_open("fk-05")
			g.hint()
			g.sheets.open_help()
		"menu":
			g.sheets.open_menu()
	g.instant = DisplayServer.get_name() == "headless"
	g.board.instant = g.instant
	g.render()
