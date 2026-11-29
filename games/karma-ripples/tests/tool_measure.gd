extends SceneTree
## Dev tool, not part of the test suite. Enumerates EVERY legal placement (8 villagers x
## 4 intentions x 120 ticks) for each scene and prints the outcome table used in README.md,
## plus difficulty buckets of 10 scenes. Run once, takes several minutes:
##   $G --headless --path . --script res://tests/tool_measure.gd

const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Placements = preload("res://scripts/karma_placements.gd")
const Analysis = preload("res://scripts/karma_analysis.gd")


func _initialize() -> void:
	## Optional range: -- <from> <to> prints rows for scenes from <= index < to (for shards).
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var from_index: int = int(args[0]) if args.size() > 1 else 0
	var to_index: int = int(args[1]) if args.size() > 1 else Scenes.COUNT
	print("| Scene | Title | Family | Threads | Baseline upset | Chain lines | Full | Partial | None | Worse | Partial villagers | Full share |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	var bucket_rows: Dictionary = {}
	for index in range(from_index, mini(to_index, Scenes.COUNT)):
		var scene: Dictionary = Scenes.scene(index)
		var base: Dictionary = Rules.new_scenario(index)
		var baseline: Dictionary = Rules.run(base)
		var result: Dictionary = Placements.enumerate_state(base, 1)
		var counts: Dictionary = result["counts"]
		var total: int = (result["placements"] as Array).size()
		var villagers: Dictionary = Placements.partial_threads(result)
		var lines: int = Rules.chain_lines(baseline).size()
		var threads: int = (scene.get("threads", []) as Array).size()
		print("| %d | %s | %s | %d | %d | %d | %d (%.1f%%) | %d | %d | %d | %d | %.1f%% |" % [
			index, scene["title"], scene.get("family", "?"), threads, Rules.upset_count(baseline), lines,
			counts["full"], 100.0 * int(counts["full"]) / total, counts["partial"], counts["none"],
			counts["worse"], villagers["villagers"], 100.0 * int(counts["full"]) / total])
		var bucket: int = index / 10
		if not bucket_rows.has(bucket):
			bucket_rows[bucket] = {"scenes": 0, "full": 0, "total": 0, "threads": 0, "chain": 0}
		var row: Dictionary = bucket_rows[bucket]
		row["scenes"] = int(row["scenes"]) + 1
		row["full"] = int(row["full"]) + int(counts["full"])
		row["total"] = int(row["total"]) + total
		row["threads"] = int(row["threads"]) + threads
		row["chain"] = int(row["chain"]) + lines
		bucket_rows[bucket] = row
		var blow: Dictionary = Analysis.blow_up(baseline)
		if not blow.is_empty():
			print("<!-- blow-up %d tick %d villager %s -->" % [index, blow["tick"], blow["villager"]])
	if args.size() > 1:
		quit(0)
		return
	print("")
	print("| Scenes | Full-solution share | Mean threads | Mean chain lines |")
	print("| --- | --- | --- | --- |")
	for bucket in bucket_rows.keys():
		var row: Dictionary = bucket_rows[bucket]
		var first: int = int(bucket) * 10
		var last: int = mini(first + 9, Scenes.COUNT - 1)
		print("| %d-%d | %.2f%% | %.1f | %.1f |" % [first, last, 100.0 * int(row["full"]) / int(row["total"]),
			float(row["threads"]) / int(row["scenes"]), float(row["chain"]) / int(row["scenes"])])
	quit(0)
