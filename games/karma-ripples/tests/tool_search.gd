extends SceneTree
## Dev tool, not part of the test suite. Searches generator attempts for a range of
## scenario indices and prints ACCEPT lines for karma_attempts.gd.
## Run: $G --headless --path . --script res://tests/tool_search.gd -- <from> <to>
## Acceptance (all must hold): baseline upset >= 3; a blow-up tick >= 2 exists; each of
## the four intentions on the loudest villager at that tick leaves upset > 0; some
## placement before the blow-up tick is full; at tick step 8: full >= 1, full < 10%,
## partial >= 4 across >= 2 villagers.

const Rules = preload("res://scripts/karma_rules.gd")
const Generator = preload("res://scripts/karma_generator.gd")
const Placements = preload("res://scripts/karma_placements.gd")
const Analysis = preload("res://scripts/karma_analysis.gd")
const MAX_ATTEMPTS: int = 3000
## Kinds that must not untangle a hold, patience or insult scene (offer help is allowed to be shared).
const EXCLUSIVE: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var from_index: int = int(args[0]) if args.size() > 0 else 3
	var to_index: int = int(args[1]) if args.size() > 1 else from_index + 1
	for index in range(from_index, to_index):
		var found: bool = false
		var reasons: Dictionary = {}
		for attempt in range(MAX_ATTEMPTS):
			var verdict: String = _try(index, attempt)
			if verdict.begins_with("ACCEPT"):
				print(verdict)
				found = true
				break
			reasons[verdict] = int(reasons.get(verdict, 0)) + 1
		if not found:
			print("NOT_FOUND %d %s" % [index, JSON.stringify(reasons)])
	quit(0)


func _try(index: int, attempt: int) -> String:
	var scene: Dictionary = Generator.build(index, attempt)
	if scene.is_empty():
		return "invalid"
	if Generator.band_for(index) >= 3 and not (scene["threads"] as Array).has("third pair"):
		return "no_third_pair"
	var base: Dictionary = Rules.from_scene(index, scene)
	var baseline: Dictionary = Rules.run(base)
	if Rules.upset_count(baseline) < 3:
		return "baseline"
	var blow: Dictionary = Analysis.blow_up(baseline)
	if blow.is_empty() or int(blow["tick"]) < 2:
		return "blow"
	for upset in Analysis.grasp_upsets(base, blow):
		if int(upset) == 0:
			return "grasp_full"
	var kind: String = Generator.family_for(index)
	var first: Dictionary = _earliest_full(base, int(blow["tick"]), kind)
	if first.is_empty():
		return "no_upstream_full"
	var sampled: Dictionary = Placements.enumerate_state(base, 8)
	var counts: Dictionary = sampled["counts"]
	var total: int = (sampled["placements"] as Array).size()
	if int(counts["full"]) < 1 or int(counts["full"]) * 10 >= total:
		return "full_share"
	var partial_villagers: Dictionary = {}
	var partial: int = 0
	for p in sampled["placements"]:
		if p["outcome"] == Placements.PARTIAL:
			partial += 1
			partial_villagers[p["villager"]] = true
	if kind != "offer_help":
		for p in sampled["placements"]:
			if p["outcome"] == Placements.FULL and str(p["kind"]) != kind \
					and EXCLUSIVE.has(str(p["kind"])):
				return "cross_kind"
	var need_villagers: int = 3 if Generator.band_for(index) >= 4 else 2
	if partial < 4 or partial_villagers.size() < need_villagers:
		return "partial"
	return "ACCEPT %d %d %s %s %d %d" % [index, attempt, first["villager"], first["kind"],
		int(first["tick"]), int(blow["tick"])]


## Earliest full placement that uses the intended intention kind.
func _earliest_full(base: Dictionary, before: int, kind: String) -> Dictionary:
	for tick in range(before):
		for person in base["villagers"]:
			var placed: Dictionary = Rules.place_intention(base, str(person["id"]), kind, tick)
			if bool(placed["ok"]) and Rules.upset_count(Rules.run(placed["state"])) == 0:
				return {"villager": person["id"], "kind": kind, "tick": tick}
	return {}
