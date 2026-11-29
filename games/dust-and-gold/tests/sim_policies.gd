extends RefCounted
## Scripted players for the garden tests. Not a test itself (no test_ prefix).
## Placement is greedy for every policy: the open square and tile that leave the
## garden most beautiful after the turn. Policies differ only in when they sweep.

const Rules = preload("res://scripts/dust_rules.gd")
const GardenRun = preload("res://scripts/garden_run.gd")

const SWEEP_NEAR_PEAK: int = 0
const SWEEP_LATE: int = 1
const CLING: int = 2
const LATE_SHARE: float = 0.75


static func policy_name(policy: int) -> String:
	if policy == SWEEP_NEAR_PEAK:
		return "sweep near peak"
	if policy == SWEEP_LATE:
		return "sweep late"
	return "cling"


## Plays one garden to its end. Returns the banked total, result and sweep count.
## unlimited: the target is lifted so the run plays its whole budget (measurement only).
static func play(index: int, policy: int, unlimited: bool = false) -> Dictionary:
	var run: Dictionary = GardenRun.start(index)
	if unlimited:
		run["target"] = 1000000000
	var guard: int = 0
	while String(run["status"]) == GardenRun.PLAYING and guard < 400:
		guard += 1
		var board: Dictionary = run["board"]
		var choice: Dictionary = _best_placement(board)
		if choice.is_empty() or _should_sweep(board, policy):
			if Rules.tile_count(board) == 0:
				break
			run = GardenRun.sweep(run)["run"]
			continue
		run = GardenRun.place(run, int(choice["cell"]), int(choice["kind"]))["run"]
	return {
		"banked": int(run["run_banked"]),
		"status": String(run["status"]),
		"passed": String(run["status"]) == GardenRun.PASSED,
		"placed": int(run["placed"]),
		"sweeps": int(run["board"]["sweeps"]),
		"target": int(run["target"]),
	}


static func _should_sweep(board: Dictionary, policy: int) -> bool:
	if Rules.is_locked(board):
		return true
	var beauty: int = Rules.beauty(board)
	var peak: int = int(board["peak"])
	if policy == SWEEP_NEAR_PEAK:
		if beauty < peak:
			return true
		for cell in board["cells"]:
			if Rules.is_tile_kind(int(cell["kind"])) and not bool(cell["dust"]):
				if int(cell["age"]) >= int(board["dust_age"]) - 1:
					return true
		return false
	if policy == SWEEP_LATE:
		return float(beauty) < LATE_SHARE * float(peak)
	return false


static func _best_placement(board: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = -1
	for cell in range(board["cells"].size()):
		var square: Dictionary = board["cells"][cell]
		if int(square["kind"]) != Rules.EMPTY or bool(square["dust"]):
			continue
		for kind in board["kinds"]:
			var result: Dictionary = Rules.place(board, cell, int(kind))
			if not bool(result["ok"]):
				continue
			var score: int = Rules.beauty(result["state"])
			if score > best_score:
				best_score = score
				best = {"cell": cell, "kind": int(kind)}
	return best
