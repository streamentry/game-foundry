extends SceneTree
## Daily deal: the table is valid and solver-won, dates map to days, the flow parks and
## returns the numbered deal, a cleared daily is recorded and survives a reload, and
## nothing about a missed day is lost or shown as a broken streak.
const R = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const Table = preload("res://scripts/daily_deals.gd")
const SAVE := "user://freecell_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _table() -> void:
	var deals: Array = Table.DEALS
	expect(deals.size() >= 365, "at least a year of daily deals (%d)" % deals.size())
	var seen := {}
	for d in deals:
		expect(int(d) >= 1 and int(d) <= 999999, "deal %d in range" % d)
		seen[d] = true
	expect(seen.size() == deals.size(), "daily deals are unique")
	# Spot-check: the solver wins sampled entries, and replaying its line is legal.
	for i in [0, 16, deals.size() / 2, deals.size() - 1]:
		var st := R.deal(int(deals[i]))
		var path := R.solve(st, 4000)
		var ok := not path.is_empty()
		for m in path:
			if not R.can_move(st, m):
				ok = false
				break
			st = R.apply(st, m)
		expect(ok and R.won(st), "daily day %d (deal %d) is won by the solver" % [i, deals[i]])


func _dates() -> void:
	expect(Daily.day_index(2026, 12, 1) == 0, "START is day 0")
	expect(Daily.day_index(2026, 12, 17) == 16, "17 Dec 2026 is day 16")
	expect(Daily.day_index(2027, 1, 1) == 31, "new year is day 31")
	expect(Daily.day_index(2028, 3, 1) - Daily.day_index(2028, 2, 28) == 2, "leap day counted")
	var n: int = Table.DEALS.size()
	expect(Daily.deal_for(n) == Daily.deal_for(0), "days past the table cycle through it")
	expect(Daily.deal_for(-1) == Daily.deal_for(n - 1), "days before START still get a won deal")
	expect(Daily.mark([3, 1], 1) == [1, 3], "marking is unique and sorted")
	expect(Daily.mark([], 5).size() == 1, "marking adds a day")
	expect(Daily.week([10, 12, 16], 16) == [true, false, true, false, false, false, true], "week row marks the last seven days")


func _flow() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame
	scene.today_override = 16
	scene.new_deal(42)
	scene._qa_play(5)
	var parked: String = R.key(scene.st)
	var played_before: int = scene.games_played
	scene.play_daily()
	expect(scene.daily_day == 16, "today's deal is open")
	expect(scene.deal_no == Daily.deal_for(16), "it is the table's deal for today")
	expect(scene.title_sub.text.begins_with("Daily deal"), "board label says Daily deal")
	expect(scene.games_played == played_before, "parking a numbered deal does not count it as played")
	scene._qa_play(1000)
	expect(scene.done, "the daily deal can be finished")
	expect(scene.daily_cleared.has(16), "cleared daily is recorded")
	expect(scene.daily_cleared_today(), "today shows as cleared")
	scene.next_deal()
	expect(scene.daily_day == -1 and scene.deal_no == 42, "back to the parked deal 42")
	expect(R.key(scene.st) == parked and scene.moves == 5, "the parked position is restored")
	# Reload: the cleared day and the home deal survive.
	scene.play_daily()
	scene.queue_free()
	await process_frame
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.instant = true
	root.add_child(again)
	for i in 3:
		await process_frame
	again.today_override = 16
	expect(again.daily_cleared.has(16), "cleared daily survives a reload")
	expect(again.daily_day == 16, "an open daily deal survives a reload")
	again.next_deal()
	expect(again.deal_no == 42 and again.moves == 5, "parked deal survives a reload")
	# A missed day: the menu still opens, nothing is taken away.
	again.today_override = 40
	expect(not again.daily_cleared_today(), "a new day starts uncleared")
	expect(again.daily_cleared.has(16), "earlier cleared days are kept after a gap")
	again.sheets.open_menu()
	await process_frame
	var btn: Node = again.sheet_layer.find_child("DailyButton", true, false)
	expect(btn != null and (btn as Button).text == "Today's deal", "menu offers today's deal")
	var row: Node = again.sheet_layer.find_child("WeekRow", true, false)
	expect(row != null and (row as Control).accessibility_name.begins_with("This week: 0 of 7"), "week row has an accessible name")
	for l in again.sheet_layer.find_children("*", "Label", true, false):
		var t := (l as Label).text.to_lower()
		expect(not ("streak" in t or "lost" in t or "missed" in t), "no streak pressure: %s" % t)
	again.queue_free()
	await process_frame
	_clean()


func _run() -> void:
	_table()
	_dates()
	await _flow()
	print("daily checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
