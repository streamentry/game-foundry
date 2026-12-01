extends SceneTree
## Shared hint bookkeeping: nudge before reveal, counts persist, solve note text.
const HintLog = preload("res://scripts/hint_log.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	HintLog.clear_all()
	var reveal := {"kind": "reveal", "cells": [3], "area": [3, 4], "text": "look", "reveal_text": "here"}
	expect(HintLog.step("0", "A", reveal) == "nudge", "first press on a board is a nudge")
	expect(HintLog.used("0") == 0, "a nudge is not counted")
	expect(HintLog.step("0", "A", reveal) == "reveal", "second press on the same board reveals")
	expect(HintLog.used("0") == 1, "a reveal is counted")
	expect(HintLog.step("0", "B", reveal) == "nudge", "a changed board needs a fresh nudge")
	expect(HintLog.step("1", "B", reveal) == "nudge", "another level needs a fresh nudge")
	expect(HintLog.step("0", "B", {"kind": "mistake", "cells": [1]}) == "mistake", "mistakes pass through")
	expect(HintLog.step("0", "B", reveal) == "nudge", "a mistake clears the pending nudge")
	expect(HintLog.step("0", "B", {"kind": "none"}) == "none", "solved boards report none")
	expect(HintLog.solved_note("0") == "Solved with 1 hint.", "singular solve note")
	expect(HintLog.solved_note("7") == "", "no note without hints")
	HintLog.step("0", "C", reveal)
	HintLog.step("0", "C", reveal)
	expect(HintLog.solved_note("0") == "Solved with 2 hints.", "plural solve note")
	HintLog._loaded = false
	HintLog._counts = {}
	expect(HintLog.used("0") == 2, "counts survive a restart")
	HintLog.clear_all()
	expect(HintLog.used("0") == 0, "clear_all resets counts")
	print("hint log checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
