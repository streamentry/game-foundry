extends SceneTree
## Porch ledger (scripts/ledger.gd): milestones from wins and best kings, newly earned ids,
## and the next-neighbour key. Pure: no scene, no save file. Prints checks=N failures=M.
const Ledger = preload("res://scripts/ledger.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(15.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ledger test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	expect(Ledger.IDS.size() == 7, "seven milestones")
	for id in Ledger.IDS:
		expect(Ledger.TITLES.has(id), "every milestone has a title: %s" % id)

	expect(Ledger.earned([0, 0, 0], 0) == [], "zero wins earns nothing")
	expect(Ledger.earned([1, 0, 0], 0) == ["first_win", "beat_june"], "first win against June earns first_win and beat_june")
	expect(Ledger.earned([0, 1, 0], 0) == ["first_win", "beat_walt"], "a Walt win earns beat_walt only")
	expect(Ledger.earned([0, 0, 1], 0) == ["first_win", "beat_rosa"], "a Rosa win earns beat_rosa only")
	expect(Ledger.earned([1, 1, 1], 0) == ["first_win", "beat_june", "beat_walt", "beat_rosa"], "all three neighbours earn their milestones")
	expect(Ledger.earned([10, 0, 0], 0) == ["first_win", "beat_june", "ten_wins"], "ten total wins earns ten_wins")
	expect(Ledger.earned([9, 0, 0], 0) == ["first_win", "beat_june"], "nine total wins does not earn ten_wins")
	expect(Ledger.earned([9, 8, 8], 0) == ["first_win", "beat_june", "beat_walt", "beat_rosa", "ten_wins", "twentyfive_wins"], "25 total wins earns twentyfive_wins too")
	expect(Ledger.earned([1, 0, 0], 2) == ["first_win", "beat_june"], "two kings in one game is not enough")
	expect(Ledger.earned([1, 0, 0], 3) == ["first_win", "beat_june", "three_kings"], "three kings in one game earns three_kings")

	expect(Ledger.newly([], ["first_win"]) == ["first_win"], "newly: first milestone is new")
	expect(Ledger.newly(["first_win"], ["first_win", "beat_june"]) == ["beat_june"], "newly: only the added id")
	expect(Ledger.newly(["first_win"], ["first_win"]) == [], "newly: nothing new")
	expect(Ledger.newly(["first_win"], []) == [], "newly: nothing after")

	expect(Ledger.next_neighbour("win", 0) == 1, "a win against June suggests Walt")
	expect(Ledger.next_neighbour("win", 1) == 2, "a win against Walt suggests Rosa")
	expect(Ledger.next_neighbour("win", 2) == -1, "a win against Rosa suggests nobody")
	expect(Ledger.next_neighbour("loss", 0) == -1, "a loss suggests nobody")
	expect(Ledger.next_neighbour("draw", 1) == -1, "a draw suggests nobody")

	print("ledger checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
