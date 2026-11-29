extends SceneTree
## Content and twist checks for every guest in every memory state. Exhaustive walks:
## listening-only paths must all reveal; reactive-only and tea-then-reactive paths must never reveal.
## Also checks the three-night schedule, returning regulars and the difficulty ramp.

const Data = preload("res://scripts/guests.gd")
const Rules = preload("res://scripts/guest_rules.gd")

var checks: int = 0
var failures: int = 0
var leaves_checked: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_schedule()
	_check_graphs()
	var memories: Array = [{}, {"__": "stormed"}, {"__": "revealed"}, {"__": "left"}]
	for guest_id in Data.unique_ids():
		for template in memories:
			var memory: Dictionary = {}
			if not template.is_empty():
				memory[guest_id] = template["__"]
			var start: Dictionary = _state_for(guest_id, memory)
			_check_listen_paths(guest_id, memory, start)
			_check_reactive_paths(guest_id, memory, start)
			_check_tea_paths(guest_id, memory, start)
	_check_returning_regulars()
	_check_reply_order()
	_check_ramp()
	_print_policy_table()
	print("Difficult Guest content: %d checks, %d failures, %d leaves walked" % [checks, failures, leaves_checked])
	quit(0 if failures == 0 else 1)


static func _listen_only(state: Dictionary) -> Dictionary:
	for raw in Rules.options(state):
		if String(raw["kind"]) == "listen":
			return Rules.choose(state, String(raw["id"]))["state"]
	return state


func _state_for(guest_id: String, memory: Dictionary) -> Dictionary:
	for night in range(1, Data.night_count() + 1):
		if Data.NIGHTS[night - 1].has(guest_id):
			var state: Dictionary = Rules.new_night(night, {}, memory)
			var guard: int = 0
			while Rules.current_guest(state) != guest_id and guard < 10:
				while String(state["phase"]) != "done":
					state = _listen_only(state)
				state = Rules.next_guest(state)["state"]
				guard += 1
			return state
	return {}


func _walk(state: Dictionary, kinds: Array, tea_first: bool, out: Array) -> void:
	if String(state["phase"]) == "done":
		out.append(state)
		return
	var options: Array = Rules.options(state)
	if options.is_empty():
		out.append(state)
		return
	for raw in options:
		var option: Dictionary = raw
		if not kinds.has(String(option["kind"])):
			continue
		var base: Dictionary = state
		if tea_first:
			base = Rules.pour_tea(state)["state"]
		var next: Dictionary = Rules.choose(base, String(option["id"]))["state"]
		_walk(next, kinds, tea_first, out)


func _check_listen_paths(guest_id: String, memory: Dictionary, start: Dictionary) -> void:
	var tag: String = "%s (memory %s)" % [guest_id, str(memory.get(guest_id, "none"))]
	var leaves: Array = []
	_walk(start, ["listen"], false, leaves)
	expect(not leaves.is_empty(), "%s: has listening paths" % tag)
	var revealed_all: bool = true
	var shortest: int = 99
	var longest: int = 0
	for leaf in leaves:
		leaves_checked += 1
		if String(leaf["outcome"]) != "revealed":
			revealed_all = false
		var beats: int = int(leaf["beats"])
		shortest = mini(shortest, beats)
		longest = maxi(longest, beats)
	expect(revealed_all, "%s: every listening-only path reveals the worry" % tag)
	expect(shortest >= 4 and longest <= 7, "%s: listening takes 4 to 7 beats (saw %d to %d)" % [tag, shortest, longest])


func _check_reactive_paths(guest_id: String, memory: Dictionary, start: Dictionary) -> void:
	var tag: String = "%s (memory %s)" % [guest_id, str(memory.get(guest_id, "none"))]
	var leaves: Array = []
	_walk(start, ["react"], false, leaves)
	expect(not leaves.is_empty(), "%s: has reactive paths" % tag)
	var revealed_any: bool = false
	var stormed_any: bool = false
	for leaf in leaves:
		leaves_checked += 1
		if String(leaf["outcome"]) == "revealed":
			revealed_any = true
		if String(leaf["outcome"]) == "stormed":
			stormed_any = true
	expect(not revealed_any, "%s: no reactive-only path reveals the worry" % tag)
	expect(stormed_any, "%s: a reactive path can end in a walk-out" % tag)


func _check_tea_paths(guest_id: String, memory: Dictionary, start: Dictionary) -> void:
	var tag: String = "%s (memory %s)" % [guest_id, str(memory.get(guest_id, "none"))]
	var leaves: Array = []
	_walk(start, ["react"], true, leaves)
	var revealed_any: bool = false
	for leaf in leaves:
		leaves_checked += 1
		if String(leaf["outcome"]) == "revealed":
			revealed_any = true
	expect(not revealed_any, "%s: pouring tea before each witty reply never reveals" % tag)


func _check_schedule() -> void:
	expect(Data.night_count() >= 3, "at least three nights")
	expect(Data.unique_ids().size() >= 15, "at least fifteen guests (saw %d)" % Data.unique_ids().size())
	expect(Data.GUESTS.size() == Data.unique_ids().size(), "every scheduled guest has dialogue")
	for night in Data.NIGHTS:
		expect(night.size() == 6, "each night has six visits")
	var returning: Array = []
	for guest_id in Data.unique_ids():
		if Data.visits_for(guest_id) > 1:
			returning.append(guest_id)
			expect(String(Data.GUESTS[guest_id]["group"]) == "regular" or String(Data.GUESTS[guest_id]["group"]) == "friend",
				"%s returns on a later night" % guest_id)
	expect(returning.size() >= 3, "at least three guests return on later nights (saw %d)" % returning.size())
	var regulars: int = 0
	for guest_id in Data.unique_ids():
		if String(Data.GUESTS[guest_id]["group"]) == "regular":
			regulars += 1
	expect(regulars >= 5, "at least five regulars (saw %d)" % regulars)


func _check_graphs() -> void:
	var endings: Array = ["reveal", "storm", "leave"]
	for guest_id in Data.unique_ids():
		var guest: Dictionary = Data.GUESTS[guest_id]
		var nodes: Dictionary = guest["nodes"]
		expect(not String(guest["name"]).strip_edges().is_empty() and not String(guest["role"]).strip_edges().is_empty(),
			"%s has a name and a role" % guest_id)
		expect(int(guest["threshold"]) > int(guest["start"]), "%s must open up from a lower start" % guest_id)
		expect(nodes.has("open"), "%s has an opening node" % guest_id)
		for ending_id in ["reveal", "storm", "leave"]:
			expect(nodes.has(ending_id) and nodes[ending_id].has("ending"), "%s has %s ending" % [guest_id, ending_id])
		for opener in guest.get("openers", {}).values():
			expect(nodes.has(String(opener)), "%s opener %s exists" % [guest_id, opener])
		for node_id in nodes:
			var node: Dictionary = nodes[node_id]
			expect(not String(node.get("says", "")).strip_edges().is_empty(), "%s/%s has text" % [guest_id, node_id])
			if node.has("ending"):
				expect(["revealed", "stormed", "left"].has(node["ending"]), "%s/%s ending is known" % [guest_id, node_id])
				expect(not String(node.get("ledger", "")).strip_edges().is_empty(), "%s/%s has a ledger line" % [guest_id, node_id])
				continue
			var options: Array = node.get("options", [])
			expect(options.size() == 4, "%s/%s offers four replies" % [guest_id, node_id])
			var seen: Dictionary = {}
			var listens: int = 0
			var reacts: int = 0
			for raw in options:
				var option: Dictionary = raw
				var option_id: String = String(option["id"])
				expect(not option_id.is_empty() and not seen.has(option_id), "%s/%s option id unique" % [guest_id, node_id])
				seen[option_id] = true
				expect(not String(option["text"]).strip_edges().is_empty(), "%s/%s option text not empty" % [guest_id, node_id])
				expect(nodes.has(String(option["next"])) and not endings.has(String(option["next"])),
					"%s/%s option %s resolves to a conversation node" % [guest_id, node_id, option_id])
				if String(option["kind"]) == "listen":
					listens += 1
					expect(int(option["shift"]) > 0, "%s/%s listening raises openness" % [guest_id, node_id])
				else:
					reacts += 1
					expect(int(option["shift"]) < 0, "%s/%s witty reply lowers openness" % [guest_id, node_id])
			expect(listens == 2 and reacts == 2, "%s/%s has two listening and two witty replies" % [guest_id, node_id])


func _check_returning_regulars() -> void:
	for guest_id in ["corin", "harlan", "bea"]:
		var fresh_says: String = String(Data.GUESTS[guest_id]["nodes"][Rules.opener_for(guest_id, "")]["says"])
		var stormed: String = Rules.opener_for(guest_id, "stormed")
		var revealed: String = Rules.opener_for(guest_id, "revealed")
		expect(stormed != Rules.START_NODE and revealed != Rules.START_NODE and stormed != revealed,
			"%s opens differently after a walk-out and after an opening" % guest_id)
		expect(Rules.opener_for(guest_id, "left") == Rules.START_NODE, "%s opens the usual way after a leave" % guest_id)
		var a: String = String(Rules.says(_state_for(guest_id, {guest_id: "stormed"})))
		var b: String = String(Rules.says(_state_for(guest_id, {guest_id: "revealed"})))
		expect(a != b and a != fresh_says, "%s says something different after each earlier visit" % guest_id)


func _check_ramp() -> void:
	var means: Array = []
	for night in Data.NIGHTS:
		var total: int = 0
		for guest_id in night:
			total += Rules.beats_needed(guest_id)
		means.append(float(total) / float(night.size()))
	print("Listening beats per night (mean): %s" % str(means))
	expect(means[0] < means[1] and means[1] < means[2], "later nights need more listening beats")
	for night in Data.NIGHTS:
		for guest_id in night:
			expect(Rules.beats_needed(guest_id) >= 4 and Rules.beats_needed(guest_id) <= 7,
				"%s needs 4 to 7 listening beats" % guest_id)


## Plays one whole night with a policy and returns its per-visit outcomes and beats.
## mixed: every third beat of a visit is a witty reply (first witty option); otherwise listening.
func _play_night(night: int, mixed: bool) -> Array:
	var state: Dictionary = Rules.new_night(night)
	var rows: Array = []
	while not Rules.is_night_over(state):
		var guest_id: String = Rules.current_guest(state)
		var guard: int = 0
		while String(state["phase"]) != "done" and guard < 40:
			var pick_witty: bool = mixed and int(state["beats"]) % 3 == 2
			var kind: String = "react" if pick_witty else "listen"
			var chosen: String = ""
			for raw in Rules.options(state):
				if String(raw["kind"]) == kind:
					chosen = String(raw["id"])
					break
			state = Rules.choose(state, chosen)["state"]
			guard += 1
		rows.append({"guest": guest_id, "outcome": String(state["outcome"]), "beats": int(state["beats"])})
		state = Rules.next_guest(state)["state"]
	return rows


func _print_policy_table() -> void:
	for night in range(1, Data.night_count() + 1):
		var listen_rows: Array = _play_night(night, false)
		var mixed_rows: Array = _play_night(night, true)
		var listen_revealed: int = 0
		var mixed_revealed: int = 0
		var mixed_beats: float = 0.0
		var listen_beats: float = 0.0
		for row in listen_rows:
			listen_beats += float(row["beats"])
			if String(row["outcome"]) == "revealed":
				listen_revealed += 1
		for row in mixed_rows:
			mixed_beats += float(row["beats"])
			if String(row["outcome"]) == "revealed":
				mixed_revealed += 1
		print("POLICY night %d: visits %d | listening: %d revealed, %.1f beats mean | witty 1 in 3: %d revealed, %.1f beats mean" % [
			night, listen_rows.size(), listen_revealed, listen_beats / listen_rows.size(),
			mixed_revealed, mixed_beats / mixed_rows.size()])
		expect(listen_revealed == listen_rows.size(), "night %d: listening policy reveals every visit" % night)


## Reply order must not reveal the kind: no visible label, and each position holds a
## listening reply in at least a quarter of all beats.
func _check_reply_order() -> void:
	var beats: int = 0
	var listen_at: Array = [0, 0, 0, 0]
	for guest_id in Data.unique_ids():
		var nodes: Dictionary = Data.GUESTS[guest_id]["nodes"]
		for node_id in nodes:
			var node: Dictionary = nodes[node_id]
			if node.has("ending"):
				continue
			var raw: Array = node["options"]
			var first: Array = Rules.ordered_options(guest_id, node_id, raw)
			var again: Array = Rules.ordered_options(guest_id, node_id, raw)
			expect(first == again, "%s/%s reply order is stable" % [guest_id, node_id])
			expect(first.size() == 4, "%s/%s keeps all four replies" % [guest_id, node_id])
			beats += 1
			for position in range(first.size()):
				var option: Dictionary = first[position]
				if String(option["kind"]) == "listen":
					listen_at[position] += 1
				var text: String = String(option["text"])
				expect(not text.to_lower().contains("witty") and not text.to_lower().contains("reactive"),
					"%s/%s reply text does not name its kind" % [guest_id, node_id])
				expect(not text.begins_with("Listen") and not text.begins_with("Witty"),
					"%s/%s reply text has no Listen or Witty label" % [guest_id, node_id])
	print("Reply positions over %d beats, listening replies per position: %s" % [beats, str(listen_at)])
	for position in range(4):
		expect(float(listen_at[position]) / float(beats) >= 0.25,
			"listening replies reach position %d in at least 25%% of beats" % (position + 1))
