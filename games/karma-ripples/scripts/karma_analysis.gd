extends RefCounted
## Blow-up analysis for Ripples (MM-007). Pure: reads a finished no-intention run.
## "Blow-up" is the moment the last villager turns upset. The loudest villager is
## the last snapper before that moment: the one a reader is most likely to grasp at.

const Rules = preload("res://scripts/karma_rules.gd")


## Returns {} when nobody turns upset, else {tick, villager, event}.
static func blow_up(baseline: Dictionary) -> Dictionary:
	var events: Array = Rules.event_log(baseline)
	var final_id: int = -1
	for e in events:
		if e["kind"] == "mood" and str(e["text"]).ends_with("is upset"):
			final_id = int(e["id"])
	if final_id == -1:
		return {}
	var loud: String = str(events[final_id]["actor"])
	for i in range(final_id, -1, -1):
		if events[i]["kind"] == "snap":
			loud = str(events[i]["actor"])
			break
	return {"tick": int(events[final_id]["tick"]), "villager": loud, "event": final_id}


## Upset count at the end for each intention kind placed on the loudest villager
## at the blow-up tick. Index order matches Rules.KINDS.
static func grasp_upsets(base: Dictionary, blow: Dictionary) -> Array:
	var out: Array = []
	if blow.is_empty():
		return out
	for kind in Rules.KINDS:
		var placed: Dictionary = Rules.place_intention(base, str(blow["villager"]), str(kind), int(blow["tick"]))
		out.append(Rules.upset_count(Rules.run(placed["state"])))
	return out
