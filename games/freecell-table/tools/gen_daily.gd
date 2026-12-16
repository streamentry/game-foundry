extends SceneTree
## Builds the daily-deal table: for each day from DailyDeals.START, the first deal number
## 500000 + day*10 + k (k = 0..9) that the built-in solver wins within 4,000 nodes.
## Usage: godot --headless --path games/freecell-table -s tools/gen_daily.gd -- <first_day> <count>
## Prints "day,deal,solution_length" lines; tools/merge_daily.py writes scripts/daily_deals.gd.
const R = preload("res://scripts/rules.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 0
	var count := int(args[1]) if args.size() > 1 else 7
	for d in range(first, first + count):
		var found := false
		for k in 10:
			var n := 500000 + d * 10 + k
			var p := R.solve(R.deal(n), 4000)
			if not p.is_empty():
				print("%d,%d,%d" % [d, n, p.size()])
				found = true
				break
		if not found:
			print("%d,-1,0" % d)
	quit()
