extends SceneTree
## Lists the deals in a range that have no winning line at all. Every line is searched to the
## end, so a deal is only listed after a proof. Usage (tools/build_deals.py runs this):
##   Godot --headless --path games/tripeaks-table --script res://tools/gen_unwinnable.gd -- <first> <last>
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const BUDGET := 20000000


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var lost: Array = []
	var unsure: Array = []
	for n in range(int(a[0]), int(a[1]) + 1):
		var deal := R.deal(n)
		match Solver.new(deal).search(deal, BUDGET):
			Solver.LOST: lost.append(n)
			Solver.UNSURE: unsure.append(n)
	print("RESULT ", JSON.stringify({"first": int(a[0]), "last": int(a[1]), "lost": lost, "unsure": unsure}))
	quit()
