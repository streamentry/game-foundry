extends SceneTree
## Bakes the built-in journey: 12 boards per difficulty, ordered by hardness, to data/journey.json.
## Run: Godot --headless --path games/killer-sudoku-table --script res://dev/bake.gd
const G = preload("res://scripts/generator.gd")
const R = preload("res://scripts/rules.gd")
const L = preload("res://scripts/logic.gd")
const PER_TIER := 12
const POOL := 30

func _initialize() -> void:
	var out: Array = []
	for diff in 3:
		var pool: Array = []
		for s in POOL:
			var seed_no := 1 + s + diff * 1000
			var p := G.generate(seed_no, diff, float(s) / float(POOL - 1))
			if p.is_empty():
				continue
			p["hard"] = G.hardness(p)
			pool.append(p)
		pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["hard"] < b["hard"])
		print("tier %d: %d boards in pool" % [diff, pool.size()])
		for j in PER_TIER:
			var idx := roundi(float(j) * float(pool.size() - 1) / float(PER_TIER - 1))
			var p: Dictionary = pool[idx]
			var sol := ""
			for d in p["solution"]:
				sol += str(int(d))
			out.append({"d": diff, "seed": p["seed"], "cage": p["cage"], "sums": p["sums"], "sol": sol})
			print("  #%d seed %d cages %d givens %d max %d prof %s hard %.1f" % [out.size(), p["seed"], R.cage_count(p), R.singletons(p), R.max_cage(p), str(L.profile(p)), p["hard"]])
	var f := FileAccess.open("res://data/journey.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("wrote %d boards" % out.size())
	quit()
