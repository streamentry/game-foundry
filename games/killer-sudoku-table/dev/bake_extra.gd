extends SceneTree
## Extends the baked journey from its 36 boards to 60 (boards 37..60) with exactly the boards
## the runtime already deals: G.generate(9000 + n, J.diff_of(n), 0.5). The existing entries
## are kept byte for byte; only the new entries are appended.
## Run: Godot --headless --path games/killer-sudoku-table --script res://dev/bake_extra.gd
const G = preload("res://scripts/generator.gd")
const J = preload("res://scripts/journey.gd")
const R = preload("res://scripts/rules.gd")
const FIRST := 37
const LAST := 60


func _initialize() -> void:
	var text := FileAccess.get_file_as_string(J.PATH).strip_edges()
	var raw: Variant = JSON.parse_string(text)
	if not raw is Array or (raw as Array).size() != FIRST - 1 or not text.ends_with("]"):
		push_error("journey.json does not hold %d entries" % (FIRST - 1))
		quit(1)
		return
	var body := ""
	for n in range(FIRST, LAST + 1):
		var diff := J.diff_of(n)
		var p := G.generate(9000 + n, diff, 0.5)
		if p.is_empty() or not R.valid_puzzle(p):
			push_error("board %d was not generated" % n)
			quit(1)
			return
		var sol := ""
		for d in p["solution"]:
			sol += str(int(d))
		var entry := {"d": diff, "seed": int(p["seed"]), "cage": p["cage"], "sums": p["sums"], "sol": sol}
		body += "," + JSON.stringify(entry)
		print("board %d seed %d diff %d cages %d givens %d" % [n, p["seed"], diff, R.cage_count(p), R.singletons(p)])
	var out := text.substr(0, text.length() - 1) + body + "]"
	var f := FileAccess.open(J.PATH, FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("wrote %d boards" % (FIRST - 1 + LAST - FIRST + 1))
	quit()
