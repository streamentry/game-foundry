extends RefCounted
## One attempt at a garden: its placement budget, banking target, and the result.
## Pure: every function returns a new run and never mutates its input.
## A run ends in PASSED when banked points reach the target, or in FAILED when the
## placement budget is used up. When the budget runs out the garden is taken as it
## stands and banked automatically.

const Rules = preload("res://scripts/dust_rules.gd")
const Gardens = preload("res://scripts/gardens.gd")

const PLAYING: String = "playing"
const PASSED: String = "passed"
const FAILED: String = "failed"
const STATUSES: Array = [PLAYING, PASSED, FAILED]


static func start(index: int) -> Dictionary:
	var garden: Dictionary = Gardens.garden(index)
	return {
		"garden": int(garden["index"]),
		"target": int(garden["target"]),
		"budget": int(garden["placements"]),
		"placed": 0,
		"run_banked": 0,
		"status": PLAYING,
		"board": Rules.board_from_layout(garden["layout"], int(garden["seed"])),
	}


static func valid_run(run: Variant) -> bool:
	if typeof(run) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = run
	for key in ["garden", "target", "budget", "placed", "run_banked"]:
		if not Rules.is_whole(data.get(key)):
			return false
	if typeof(data.get("status")) != TYPE_STRING or not STATUSES.has(String(data["status"])):
		return false
	var garden: int = int(data["garden"])
	if garden < 0 or garden >= Gardens.count():
		return false
	if int(data["target"]) < 1 or int(data["budget"]) < 1:
		return false
	if int(data["placed"]) < 0 or int(data["placed"]) > int(data["budget"]):
		return false
	if int(data["run_banked"]) < 0:
		return false
	return Rules.valid_board(data.get("board"))


static func place(run: Dictionary, cell: int, kind: int) -> Dictionary:
	if String(run["status"]) != PLAYING:
		return _refused(run, "This attempt is over. Try the garden again.")
	var result: Dictionary = Rules.place(run["board"], cell, kind)
	if not bool(result["ok"]):
		return _refused(run, String(result["reason"]))
	var next: Dictionary = run.duplicate(true)
	next["board"] = result["state"]
	next["placed"] = int(run["placed"]) + 1
	var banked: int = 0
	if int(next["placed"]) >= int(next["budget"]):
		banked = Rules.banked_value(next["board"])
		next["run_banked"] = int(run["run_banked"]) + banked
		next["status"] = _result(next)
	return {"ok": true, "reason": "", "banked": banked, "run": next}


static func sweep(run: Dictionary) -> Dictionary:
	if String(run["status"]) != PLAYING:
		return _refused(run, "This attempt is over. Try the garden again.")
	var result: Dictionary = Rules.sweep(run["board"])
	if not bool(result["ok"]):
		return _refused(run, String(result["reason"]))
	var next: Dictionary = run.duplicate(true)
	next["board"] = result["state"]
	next["run_banked"] = int(run["run_banked"]) + int(result["banked"])
	next["status"] = _result(next)
	return {"ok": true, "reason": "", "banked": int(result["banked"]), "run": next}


static func points_left(run: Dictionary) -> int:
	return maxi(0, int(run["target"]) - int(run["run_banked"]))


static func _result(run: Dictionary) -> String:
	if int(run["run_banked"]) >= int(run["target"]):
		return PASSED
	if int(run["placed"]) >= int(run["budget"]):
		return FAILED
	return PLAYING


static func _refused(run: Dictionary, reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "banked": 0, "run": run}
