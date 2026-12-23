extends SceneTree
## Makes a pool of boards for one mode and difficulty and writes it to a JSON file; run several at
## once, then dev/pick_modes.py orders the pools and writes data/<mode>.json.
## Godot --headless --path . --script res://dev/bake_modes.gd -- <dots|ops> <diff> <first seed> <count> <out file>
const R = preload("res://scripts/rules.gd")
const C = preload("res://scripts/clues.gd")
const CL = preload("res://scripts/clue_logic.gd")
const CG = preload("res://scripts/clue_generator.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: Array = []
	for s in int(a[3]):
		var t0 := Time.get_ticks_msec()
		var p := CG.make(a[0], int(a[2]) + s, int(a[1]))
		if p.is_empty():
			print("%s %s seed %d: none in %d ms" % [a[0], a[1], int(a[2]) + s, Time.get_ticks_msec() - t0])
			continue
		var prof := CL.profile(p)
		if prof.is_empty() or not C.valid(p):
			push_error("bad board")
			continue
		var e := {"d": int(a[1]), "seed": p["seed"], "sol": "".join(PackedStringArray(p["solution"].map(func(d: int) -> String: return str(d)))), "prof": prof}
		if a[0] == "dots":
			e["given"] = p["givens"]
		else:
			e["cage"] = p["cage"]
			e["sums"] = p["sums"]
			e["ops"] = p["ops"]
			e["single"] = R.singletons(p)
		out.append(e)
		print("%s %s seed %d: %d ms, tiers %s, %s" % [a[0], a[1], p["seed"], Time.get_ticks_msec() - t0, prof,
			"givens %d" % p["givens"].size() if a[0] == "dots" else "cages %d singles %d %s" % [p["sums"].size(), R.singletons(p), ["+", "-", "x", "/"].map(func(o: String) -> int: return p["ops"].count(o))]])
	var f := FileAccess.open(a[4], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()
