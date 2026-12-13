extends SceneTree
const G = preload("res://scripts/generator.gd")
const R = preload("res://scripts/rules.gd")
const L = preload("res://scripts/logic.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var diff := int(a[0]); var n := int(a[1]); var ramp := float(a[2])
	var fails := 0; var total := 0
	for s in n:
		var t0 := Time.get_ticks_msec()
		var p := G.generate(s + 1, diff, ramp)
		var ms := Time.get_ticks_msec() - t0
		total += ms
		if p.is_empty():
			fails += 1
			print("seed %d FAILED %d ms" % [s + 1, ms]); continue
		print("seed %d ok %d ms attempts %d cages %d givens %d max %d prof %s hard %.1f" % [s + 1, ms, p["attempts"], R.cage_count(p), R.singletons(p), R.max_cage(p), str(L.profile(p)), G.hardness(p)])
	print("fails %d avg ms %d" % [fails, total / n])
	quit()
