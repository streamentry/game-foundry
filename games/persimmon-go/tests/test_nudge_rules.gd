extends SceneTree
## Nudges: the banks hold at least 20 reviewed-looking lines each with no banned phrase, the
## scheduler's rules hold (consent, caps, one per day), and only earned states offer one.
## Prints checks=N failures=M.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const R = preload("res://scripts/rules.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	expect(Nudges.OPEN_BOARD.size() >= 20, "open-board bank has at least 20 lines")
	expect(Nudges.CLOSE_GAME.size() >= 20, "close-game bank has at least 20 lines")
	expect(Scheduler.validate_bank(Nudges.OPEN_BOARD).is_empty(), "open-board lines pass the banned phrase and emoji checks")
	expect(Scheduler.validate_bank(Nudges.CLOSE_GAME).is_empty(), "close-game lines pass the banned phrase and emoji checks")
	for line in Nudges.OPEN_BOARD + Nudges.CLOSE_GAME:
		expect(not String(line).to_lower().contains("wrong"), "no nudge line uses the word wrong: %s" % line)
	var st := R.new_game(0)
	expect(Nudges.earned(st, false, "Nell", false, 0.0, false).is_empty(), "an unplayed game earns no nudge")
	var played := R.play(st, 40)
	expect(Nudges.earned(played, false, "Nell", false, 0.0, false)["type"] == "open_board", "an open game earns the open-board nudge")
	expect(Nudges.earned(played, true, "Nell", false, 0.0, false).is_empty(), "two players earn no nudge")
	expect(Nudges.earned(played, false, "Nell", true, 2.5, false)["type"] == "close_game", "a close loss earns the close-game nudge")
	expect(Nudges.earned(played, false, "Nell", true, 2.5, true).is_empty(), "a close win earns none")
	var sched := Scheduler.new()
	var refused: Dictionary = sched.try_schedule("open_board", "Nell", Nudges.OPEN_BOARD, 10)
	expect(not refused["scheduled"] and refused["reason"] == "no_consent", "without consent nothing is scheduled")
	sched.set_consent(true)
	var first: Dictionary = sched.try_schedule("open_board", "Nell", Nudges.OPEN_BOARD, 10)
	expect(first["scheduled"], "with consent a nudge is scheduled once")
	expect(not String(first["text"]).contains("{context}"), "the opponent's name fills the line")
	var second: Dictionary = sched.try_schedule("open_board", "Nell", Nudges.OPEN_BOARD, 10)
	expect(not second["scheduled"] and second["reason"] == "daily_cap", "no second nudge on the same day")
	print("nudge checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
