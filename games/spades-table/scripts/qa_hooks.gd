extends RefCounted
## QA hooks for tools/qa_shot.gd, tools/qa_capture.gd, store capture and the tests.
## Static functions that take the main scene as `host`, so main.gd stays under the
## project's line limit. main.gd keeps one-line wrappers, so callers do not change.

const AI = preload("res://scripts/ai.gd")


## Starts a fresh deal with a fixed seed, with the coach already finished and no computer delay.
static func reset(host, seed_value: int) -> void:
	host.sheets.close_sheets()
	host.step_timer.stop()
	host.scores = [0, 0]
	host.bags = [0, 0]
	host.hand_no = 1
	host.dealer = 3
	host.coach_step = host.COACH.size()
	host.game_recorded = false
	host.next_seed = seed_value
	host.instant = true
	host.deal()


## Puts the scene in a named state for captures: bid, mid, hand, win, last or help.
static func mode(host, m: String) -> void:
	match m:
		"bid":
			reset(host, 5)
			host.hint()
		"mid":
			reset(host, 7)
			if host.turn == 0:
				host.hint()
				host.confirm_bid()
			for k in 5:
				if host.phase == "play" and host.turn == 0:
					host.play_human(AI.choose(host.context(0))["card"])
				if host.phase == "trick":
					host.collect()
			host._pump()
			if host.phase == "play" and host.turn == 0:
				host.hint()
		"hand":
			reset(host, 9)
			host.hint()
			host.confirm_bid()
			var guard := 0
			while host.phase != "hand_end" and guard < 80:
				guard += 1
				if host.phase == "play" and host.turn == 0:
					host.play_human(AI.choose(host.context(0))["card"])
				elif host.phase == "trick":
					host.collect()
				else:
					host._pump()
		"win":
			reset(host, 3)
			host.scores = [512, 388]
			host.phase = "finished"
			host._record_game()
			host.render()
			host.sheets.show_win()
		"last":
			mode(host, "mid")
			host.sheets.open_last_trick()
		"help":
			reset(host, 7)
			host.hint()
			host.sheets.open_help()
	host.instant = false
	host.render()
