extends SceneTree
## Shared helper for today's board across restarts (QA checklist G7).
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	DailyBoard.clear_all()
	expect(DailyBoard.state_for("2026-12-01").is_empty(), "nothing saved yet")
	expect(not DailyBoard.was_open("2026-12-01"), "not open before any save")
	var state := {"level": 7, "entries": [1, 0, 2]}
	expect(DailyBoard.save("2026-12-01", true, state), "save succeeds")
	state["level"] = 99
	var back := DailyBoard.state_for("2026-12-01")
	expect(int(back.get("level", -1)) == 7 and back.get("entries", []).size() == 3, "state comes back as saved")
	expect(DailyBoard.was_open("2026-12-01"), "open flag kept")
	expect(DailyBoard.state_for("2026-12-02").is_empty(), "another day's board is never returned")
	expect(not DailyBoard.was_open("2026-12-02"), "another day is not open")
	expect(DailyBoard.save("2026-12-01", false, back), "save closed")
	expect(not DailyBoard.was_open("2026-12-01") and not DailyBoard.state_for("2026-12-01").is_empty(),
		"closed board keeps its state but is not reopened")
	var file := FileAccess.open(DailyBoard.PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	expect(DailyBoard.state_for("2026-12-01").is_empty() and not DailyBoard.was_open("2026-12-01"),
		"a corrupted file starts fresh")
	DailyBoard.clear_all()
	print("daily board checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
