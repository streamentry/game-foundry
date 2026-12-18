extends SceneTree
## Prints the deal numbers in [from, to) that rules.gd's solver wins within BUDGET nodes,
## one "WIN <n> <moves>" line each. Used by tools/build_winnable.py to write
## scripts/winnable_deals.gd. Usage:
##   godot --headless --script res://tools/gen_winnable.gd -- <from> <to>
const R = preload("res://scripts/rules.gd")
const BUDGET := 30000


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var from := int(args[0]) if args.size() > 0 else 1
	var to := int(args[1]) if args.size() > 1 else 101
	for n in range(from, to):
		var path := R.solve(R.deal(n), BUDGET)
		if not path.is_empty():
			print("WIN %d %d" % [n, path.size()])
		else:
			print("NO %d" % n)
	quit()
