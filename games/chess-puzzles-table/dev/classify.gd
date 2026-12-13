extends SceneTree
## Dev tool: adds facts about each candidate line so curation can pick a varied set.
## Usage: Godot --headless --script res://dev/classify.gd -- <in> <out>
const R = preload("res://scripts/rules.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var lines := FileAccess.get_file_as_string(a[0]).split("\n", false)
	var out := FileAccess.open(a[1], FileAccess.WRITE)
	var seen := {}
	for line in lines:
		if line.begins_with("#"):
			continue
		var f := line.split("|")
		if seen.has(f[1]):
			continue
		seen[f[1]] = true
		var pos := R.from_fen(f[1])
		var key := R.parse_move(f[2])
		var b: PackedInt32Array = pos["b"]
		var kp := absi(b[R.from_of(key)])
		var cap := 1 if R.is_capture(pos, key) else 0
		var after := R.apply(pos, key)
		var chk := 1 if R.in_check(after) else 0
		var nw := 0
		var nb := 0
		var white_minor := 0
		for p in b:
			if p > 0:
				nw += 1
			elif p < 0:
				nb += 1
		var bk: int = (pos["ks"] as PackedInt32Array)[1]
		var extra := ""
		if f[0] == "mate1":
			# Is it smothered / back rank? Count how many neighbours of the mated king are own pieces.
			var own := 0
			var nbrs := 0
			for t in R.attacks_from(after["b"], bk):
				nbrs += 1
				if (after["b"] as PackedInt32Array)[t] < 0:
					own += 1
			extra = "own=%d/%d" % [own, nbrs]
		var promo := 1 if R.promo_of(key) != 0 else 0
		out.store_line("%s|%d|%d|%d|%d|%d|%d|bk=%d|%s" % [line, kp, cap, chk, nw, nb, promo, bk, extra])
	out.close()
	quit()
