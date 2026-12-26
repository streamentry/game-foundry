extends RefCounted
## States for tools/qa_shot.gd, the store captures and the tests. Never reached by play.

const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")


static func run(host: Control, mode: String) -> void:
	host.instant = true
	host.coach_step = host.COACH.size()
	match mode:
		"launch":
			host.new_deal(5)
			host.hint()
		"mid":
			host.new_deal(9)
			play(host, Solver.solve(host.start_st), 17)
			host.hint()
		"stuck":
			host.new_deal(1)
			play(host, R.autoplay(host.start_st), 1000)
		"back":
			run(host, "stuck")
			host.instant = true
			host.go_back()
		"lost":
			host.new_deal(1)
			var line := R.autoplay(host.start_st)
			play(host, line, line.size() - 6)
			host.hint()
		"win":
			host.new_deal(3)
			play(host, Solver.solve(host.start_st), 1000)
		"help":
			host.new_deal(9)
			play(host, Solver.solve(host.start_st), 12)
			host.hint()
			host.sheets.open_help()
		"daily", "menu":
			host.today_override = 25
			host.daily_cleared = [19, 21, 22, 24]
			host.new_deal(12)
			if mode == "daily":
				host.play_daily()
				play(host, Solver.solve(host.start_st), 14)
			else:
				host.sheets.open_menu()
		"language":
			host.sheets.open_languages()
	host.instant = false
	host.render()


## Plays the first n moves of a line through the game's own bookkeeping.
static func play(host: Control, path: Array, n: int) -> void:
	for m in path.slice(0, n):
		host._push_undo()
		host.st = R.apply(host.st, m)
		host.moves += 1
		if R.won(host.st):
			host._finish()
	host._clear_advice()
	if host.stuck():
		host._look_back()
