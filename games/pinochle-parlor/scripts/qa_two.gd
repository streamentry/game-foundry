extends RefCounted
## Named states of the two-hand game, for tests and pictures.


static func mode(main, which: String) -> void:
	match which:
		"mid":
			main.qa_reset(7)
			main.qa_play_moves(3)
		"melds":
			for k in 300:
				main.qa_reset(7 + k)
				if main.melds[0] >= 40:
					break
			main.coach_step = 0
			main.render()
		"win":
			for k in 300:
				main.qa_reset(7 + k)
				main.qa_play_moves(main.TRICKS)
				if main.totals[0] > main.totals[1]:
					break
		"late":
			main.qa_reset(7)
			main.qa_play_moves(13)
			main.suggest_card()
		"menu":
			main.qa_reset(7)
			main.qa_play_moves(2)
			main._open_menu()
