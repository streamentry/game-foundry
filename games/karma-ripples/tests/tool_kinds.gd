extends SceneTree
## Dev tool, not part of the test suite. For every scene, lists which intention kinds fully
## solve it at any villager and any tick (step 8, as test_levels.gd), and the per-kind totals.
## Run: $G --headless --path . --script res://tests/tool_kinds.gd

const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Placements = preload("res://scripts/karma_placements.gd")


func _initialize() -> void:
	var totals: Dictionary = {}
	for kind in Rules.KINDS:
		totals[kind] = 0
	var by_family: Dictionary = {}
	for index in range(Scenes.COUNT):
		var base: Dictionary = Rules.new_scenario(index)
		var result: Dictionary = Placements.enumerate_state(base, 8)
		var solvers: Dictionary = {}
		for p in result["placements"]:
			if p["outcome"] == Placements.FULL:
				solvers[str(p["kind"])] = true
		var family: String = str(Scenes.scene(index).get("family", "?"))
		for kind in solvers.keys():
			totals[kind] = int(totals[kind]) + 1
		var key: String = "%s:%s" % [family, ",".join(solvers.keys())]
		print("S%d %s solvers=[%s]" % [index, family, ",".join(solvers.keys())])
	print("TOTALS %s of %d" % [JSON.stringify(totals), Scenes.COUNT])
	quit(0)
