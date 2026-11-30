extends RefCounted
## Enumerates every legal single placement for a scenario and classifies the
## outcome against the no-intention baseline. Pure: uses only karma_rules.gd.
##
## Outcome classes (upset = villagers upset at the final tick):
##   full    upset == 0
##   partial 0 < upset < baseline
##   none    upset == baseline
##   worse   upset > baseline

const Rules = preload("res://scripts/karma_rules.gd")

const FULL: String = "full"
const PARTIAL: String = "partial"
const NONE: String = "none"
const WORSE: String = "worse"


## Returns {"baseline": int, "placements": Array, "counts": Dictionary}.
## Every placement is {villager, kind, tick, upset, outcome}. tick_step > 1
## samples every Nth tick; the default 1 covers all 120 ticks.
static func enumerate(scenario_index: int, tick_step: int = 1) -> Dictionary:
	return enumerate_state(Rules.new_scenario(scenario_index), tick_step)


## Same as enumerate, starting from an already built state.
static func enumerate_state(base: Dictionary, tick_step: int = 1) -> Dictionary:
	var baseline: int = Rules.upset_count(Rules.run(base))
	var placements: Array = []
	var counts: Dictionary = {FULL: 0, PARTIAL: 0, NONE: 0, WORSE: 0}
	for raw in base["villagers"]:
		for kind in Rules.KINDS:
			var tick: int = 0
			while tick < Rules.LOOP_TICKS:
				var placed: Dictionary = Rules.place_intention(base, raw["id"], kind, tick)
				var upset: int = Rules.upset_count(Rules.run(placed["state"]))
				var outcome: String = classify(upset, baseline)
				counts[outcome] = int(counts[outcome]) + 1
				placements.append({
					"villager": raw["id"], "kind": kind, "tick": tick,
					"upset": upset, "outcome": outcome,
				})
				tick += tick_step
	return {"baseline": baseline, "placements": placements, "counts": counts}


static func classify(upset: int, baseline: int) -> String:
	if upset == 0:
		return FULL
	if upset > baseline:
		return WORSE
	if upset == baseline:
		return NONE
	return PARTIAL


## Distinct (villager, kind) pairs that give a partial result.
static func partial_threads(result: Dictionary) -> Dictionary:
	var villagers: Dictionary = {}
	var pairs: Dictionary = {}
	for p in result["placements"]:
		if p["outcome"] == PARTIAL:
			villagers[p["villager"]] = true
			pairs["%s/%s" % [p["villager"], p["kind"]]] = true
	return {"villagers": villagers.size(), "pairs": pairs.size()}
