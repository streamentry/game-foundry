extends RefCounted
## QA capture modes for tools/qa_shot.gd and the store screenshots. A mode may end in
## "@<locale>" (for example "mid@ja") to capture in that language. Not used in play.

const R = preload("res://scripts/rules.gd")


static func run(host, mode: String) -> void:
	var parts := mode.split("@")
	if parts.size() > 1:
		host.set_language(parts[1])
		host.relocalize()
	host.instant = true
	host.coach_step = host.COACH.size()
	match parts[0]:
		"launch", "mid":
			host.new_deal(5 if parts[0] == "launch" else host.QA_DEAL)
			if parts[0] == "mid":
				play(host, 16)
			host.hint()
		"stuck":
			host.new_deal(R.stuck_deal(1))
			host._push_undo()
			host.st = R.exhaust(host.st)
			host.moves += 24
		"win":
			host.new_deal(host.QA_DEAL)
			play(host, 1000)
		"help":
			host.new_deal(host.QA_DEAL)
			play(host, 8)
			host.hint()
			host.sheets.open_help()
		"pairs":
			host.new_deal(host.QA_DEAL)
			for k in 40:
				if k >= 4 and pick_with_partner(host.st) >= 0:
					break
				play(host, 1, k)
			host.sel = pick_with_partner(host.st)
		"menu":
			host.new_deal(host.QA_DEAL)
			host.games_played = maxi(host.games_played, 27)
			host.games_won = maxi(host.games_won, 25)
			play(host, 6)
			host.sheets.open_menu()
		"seal":
			host.games_played = 9
			host.games_won = 9
			host.new_deal(host.QA_DEAL)
			play(host, 1000)
	host.instant = false
	host.render()


## A free card with at least one free partner, preferring the one with the most.
static func pick_with_partner(st: Dictionary) -> int:
	var best := -1
	var most := 0
	var locs := R.exposed_locs(st)
	for a in locs:
		var n := 0
		for b in locs:
			if R.can_pair(st, a, b):
				n += 1
		if n > most:
			most = n
			best = a
	return best


## Plays n moves of a solver line for the host's deal, starting at move from_k.
static func play(host, n: int, from_k: int = 0) -> void:
	var path := R.solve(host.start_st, 20000)
	for k in range(from_k, mini(from_k + n, path.size())):
		host._push_undo()
		host.st = R.apply(host.st, path[k])
		host.moves += 1
		if R.won(host.st):
			host._finish()
			break
	host.sel = -1
	host.hint_move = {}
