extends SceneTree
## Ledger book: milestone and month math (scripts/book.gd), then the real scene. A page that
## crosses 10 shows its ribbon line; the menu names the next ribbon; today's page is recorded
## once and saved; an old save without daily_done loads as an empty list.
const Book = preload("res://scripts/book.gd")
const SCENE := "res://scenes/main.tscn"
const SAVE := "user://playtest_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _spawn() -> Node:
	var scene: Node = load(SCENE).instantiate()
	root.add_child(scene)
	return scene


func _delete_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _has_label(node: Node, needle: String) -> bool:
	for c in node.get_children():
		if c is Label and (c as Label).text.contains(needle):
			return true
		if _has_label(c, needle):
			return true
	return false


## Writes the tray into every empty square through main's own methods.
func _solve(scene: Node) -> void:
	for b in scene.assign.size():
		if scene.done:
			return
		if scene.assign[b] >= 0:
			continue
		var cell: Vector2i = scene._blank_cell(b)
		var t: int = scene._tile_for_value(scene._solution_at(cell))
		scene.tap_cell(cell.x, cell.y)
		scene.tap_tile(t)


func _pure() -> void:
	# total and milestone boundaries
	for t in [0, 9, 10, 24, 25, 249, 250, 1000]:
		expect(Book.total([t, 0, 0]) == t, "total of [%d, 0, 0]" % t)
		expect(Book.total([0, t, 0]) == t, "total counts every difficulty (%d)" % t)
	var table := {
		0: [[], 10], 9: [[], 10], 10: [[10], 25], 24: [[10], 25], 25: [[10, 25], 50],
		249: [[10, 25, 50, 100], 250], 250: [[10, 25, 50, 100, 250], -1], 1000: [[10, 25, 50, 100, 250], -1],
	}
	for t in table:
		expect(Book.earned(t) == table[t][0], "earned at %d" % t)
		expect(Book.next_milestone(t) == table[t][1], "next milestone at %d" % t)
	expect(Book.crossed(9, 10) == 10, "crossing 10 from 9")
	expect(Book.crossed(10, 11) == -1, "no ribbon from 10 to 11")
	expect(Book.crossed(24, 26) == 25, "crossing 25 from 24 to 26")
	expect(Book.crossed(0, 0) == -1, "no movement, no ribbon")
	expect(Book.crossed(249, 250) == 250, "crossing 250")
	expect(Book.crossed(0, 1000) == 250, "a big jump reports the largest milestone passed")

	# clean_days: format, types, duplicates, order
	var raw := ["2026-12-04", 5, "2026-1-01", "abcd-ef-gh", "2026-12-04", "2026-12-03", null, "2026/12/04"]
	expect(Book.clean_days(raw) == ["2026-12-03", "2026-12-04"], "clean_days keeps valid, unique, sorted days")
	expect(raw.size() == 8, "clean_days does not change its input")
	expect(Book.clean_days("2026-12-04").is_empty(), "clean_days of a non-array is empty")

	# clean_days: cap at the last 400 (450 distinct valid dates in date order)
	var many: Array = []
	for i in 450:
		many.append("%04d-%02d-%02d" % [2001 + i / 120, 1 + (i / 10) % 12, 1 + i % 10])
	var kept := Book.clean_days(many)
	expect(kept.size() == 400, "clean_days keeps at most 400 days")
	expect(kept[0] == many[50] and kept[399] == many[449], "clean_days keeps the most recent 400")

	# add_day: new array, added once
	var before: Array = ["2026-12-03"]
	var after := Book.add_day(before, "2026-12-04")
	expect(before.size() == 1, "add_day does not mutate its input")
	expect(after == ["2026-12-03", "2026-12-04"], "add_day appends and sorts")
	expect(Book.add_day(after, "2026-12-04").size() == 2, "add_day adds a day only once")
	expect(Book.add_day(after, "bad").size() == 2, "add_day drops a malformed day")

	# month_days and days_in_month
	var days := ["2026-12-04", "2026-11-30", "2026-12-01", "2027-12-04"]
	expect(Book.month_days(days, 2026, 12) == [1, 4], "month_days filters to the month")
	expect(Book.month_days(days, 2026, 11) == [30], "month_days for November")
	expect(Book.days_in_month(2028, 2) == 29, "2028 is a leap year")
	expect(Book.days_in_month(2026, 2) == 28, "2026 is not a leap year")
	expect(Book.days_in_month(2026, 12) == 31, "December has 31 days")
	expect(Book.days_in_month(2000, 2) == 29, "2000 is a leap year")
	expect(Book.days_in_month(1900, 2) == 28, "1900 is not a leap year")
	expect(Book.days_in_month(2026, 4) == 30, "April has 30 days")


func _scene_part() -> void:
	# A Standard practice page that crosses 10 balanced pages.
	_delete_save()
	var a := _spawn()
	await _settle(4)
	a.qa_reset(5)
	await _settle(2)
	a.ledger = [9, 0, 0]
	_solve(a)
	expect(a.done, "the page balances")
	expect(a.ribbon_earned == 10, "balancing the tenth page earns the 10 ribbon")
	await _settle(2)
	expect(_has_label(a.sheet_layer, "reaches 10"), "the summary card names the ribbon")
	a.sheets.close_all()
	a._open_menu()
	await _settle(2)
	expect(_has_label(a.sheet_layer, "Next ribbon at 25"), "the menu names the next ribbon")
	a.sheets.close_all()
	a.queue_free()
	await _settle(2)

	# Today's page is recorded once and saved.
	_delete_save()
	var b := _spawn()
	await _settle(4)
	b.open_today()
	await _settle(2)
	_solve(b)
	expect(b.done, "today's page balances")
	var today: String = b.today_str()
	expect(b.daily_done.count(today) == 1, "today's page is recorded once in daily_done")
	var saved: Dictionary = b.read_data()
	expect(Array(saved.get("daily_done", [])).has(today), "daily_done is saved with the page")
	b.sheets.close_all()
	b.queue_free()
	await _settle(2)

	# An old save without daily_done loads as an empty list; a malformed one is cleaned.
	_delete_save()
	var c := _spawn()
	await _settle(3)
	c.save_data({"first_day": c.today_str(), "ledger": [1, 0, 0], "boards": {}, "current": {},
		"practice_seed": 2, "coach": 3, "reduced_motion": false})
	c.queue_free()
	await _settle(2)
	var d := _spawn()
	await _settle(4)
	expect(d.daily_done.is_empty(), "an old save without daily_done loads with an empty list")
	expect(d.ledger[0] == 1, "an old save keeps its ledger")
	d.queue_free()
	await _settle(2)

	_delete_save()
	var e := _spawn()
	await _settle(3)
	e.save_data({"first_day": e.today_str(), "ledger": [0, 0, 0], "boards": {}, "current": {},
		"practice_seed": 2, "coach": 3, "reduced_motion": false,
		"daily_done": ["bad", 5, "2026-1-01", e.today_str(), e.today_str()]})
	e.queue_free()
	await _settle(2)
	var f := _spawn()
	await _settle(4)
	expect(f.daily_done == [f.today_str()], "malformed daily_done entries are dropped on load")
	f.queue_free()
	await _settle(2)
	_delete_save()


func _run() -> void:
	_pure()
	await _scene_part()
	print("book checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
