extends RefCounted
## Pure rules for The Difficult Guest. No scene, input or clock dependencies.
## Dialogue lives in guests*.gd; this file moves the conversation graph and the openness meter.
## Every function returns new state; invalid input returns ok=false with the state unchanged.

const Data = preload("res://scripts/guests.gd")
const Copy = preload("res://scripts/copy.gd")

const START_NODE: String = "open"
const STORM_AT: int = -3
const MAX_BEATS: int = 10
const CALM_MAX: int = 1
const MAX_STEP: float = 0.25
const HINT_AFTER: int = 3
const TRACK_HINT_AFTER: int = 4
const PLAIN_HINT_AFTER: int = 5
const TYPE_RATE: Dictionary = {"slow": 16.0, "normal": 36.0}
const OUTCOMES: Array = ["revealed", "stormed", "left"]
const TALLY_ORDER: Array = ["revealed", "stormed", "left"]
const TALLY_VERBS: Dictionary = {"revealed": "opened up", "stormed": "walked out", "left": "left"}
const NUMBER_WORDS: Array = ["zero", "one", "two", "three", "four", "five", "six"]


static func new_night(night: int, revealed: Dictionary = {}, memory: Dictionary = {}, streak: int = 0) -> Dictionary:
	if night < 1 or night > Data.night_count():
		return {}
	var order: Array = Data.NIGHTS[night - 1].duplicate()
	return _fresh(order, night, revealed, memory, streak)


static func resume(saved: Dictionary, revealed: Dictionary, memory: Dictionary, streak: int) -> Dictionary:
	var night: int = int(saved.get("night", 0))
	if night < 1 or night > Data.night_count():
		return {"ok": false, "state": {}}
	var order: Array = Data.NIGHTS[night - 1].duplicate()
	var index: int = int(saved.get("index", -1))
	if index < 0 or index >= order.size():
		return {"ok": false, "state": {}}
	var guest_id: String = String(order[index])
	var nodes: Dictionary = Data.GUESTS[guest_id]["nodes"]
	var node_id: String = String(saved.get("node", ""))
	if not nodes.has(node_id):
		return {"ok": false, "state": {}}
	var phase: String = String(saved.get("phase", ""))
	if phase != "talking" and phase != "done":
		return {"ok": false, "state": {}}
	var state: Dictionary = _fresh(order, night, revealed, memory, streak)
	state["index"] = index
	state["node"] = node_id
	state["phase"] = phase
	state["openness"] = int(saved.get("openness", 0))
	state["beats"] = int(saved.get("beats", 0))
	state["calm"] = clampi(int(saved.get("calm", 0)), 0, CALM_MAX)
	state["outcome"] = String(saved.get("outcome", ""))
	state["tea"] = int(saved.get("tea", 0))
	state["note"] = String(saved.get("note", ""))
	var reply: Variant = saved.get("last_reply", "")
	state["last_reply"] = String(reply) if typeof(reply) == TYPE_STRING else ""
	state["ledger"] = _clean_ledger(saved.get("ledger", []))
	state["typed"] = float(says(state).length())
	return {"ok": true, "state": state}


static func snapshot(state: Dictionary) -> Dictionary:
	return {
		"night": int(state.get("night", 0)),
		"index": int(state["index"]),
		"phase": String(state["phase"]),
		"node": String(state["node"]),
		"openness": int(state["openness"]),
		"beats": int(state["beats"]),
		"calm": int(state["calm"]),
		"outcome": String(state["outcome"]),
		"tea": int(state["tea"]),
		"note": String(state["note"]),
		"last_reply": String(state.get("last_reply", "")),
		"ledger": state["ledger"].duplicate(true),
	}


## Night-end tally: one entry per visit in ledger order. Entries with an unknown outcome are ignored.
static func night_tally(state: Dictionary) -> Dictionary:
	var outcomes: Array = []
	var counts: Dictionary = {"revealed": 0, "stormed": 0, "left": 0}
	for entry in state.get("ledger", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var outcome: String = String(entry.get("outcome", ""))
		if not OUTCOMES.has(outcome):
			continue
		outcomes.append(outcome)
		counts[outcome] = int(counts[outcome]) + 1
	return {
		"outcomes": outcomes,
		"revealed": int(counts["revealed"]),
		"stormed": int(counts["stormed"]),
		"left": int(counts["left"]),
	}


## A calm one-sentence summary of the night. Only the first clause names "guest(s)"; zero counts are omitted.
static func tally_sentence(tally: Dictionary) -> String:
	var clauses: Array = []
	for outcome in TALLY_ORDER:
		var count: int = int(tally.get(outcome, 0))
		if count <= 0:
			continue
		var verb: String = String(TALLY_VERBS[outcome])
		if clauses.is_empty():
			clauses.append("%s %s %s" % [_number_word(count), "guest" if count == 1 else "guests", verb])
		else:
			clauses.append("%s %s" % [_number_word(count), verb])
	if clauses.is_empty():
		return "Nobody came to the stall tonight."
	return "Tonight " + _join_clauses(clauses) + "."


static func _number_word(count: int) -> String:
	if count >= 1 and count < NUMBER_WORDS.size():
		return String(NUMBER_WORDS[count])
	return str(count)


static func _join_clauses(clauses: Array) -> String:
	var text: String = ""
	var last: int = clauses.size() - 1
	for i in range(clauses.size()):
		if i == 0:
			text = String(clauses[i])
		elif i == last:
			text += " and " + String(clauses[i])
		else:
			text += ", " + String(clauses[i])
	return text


static func current_guest(state: Dictionary) -> String:
	var order: Array = state["order"]
	var index: int = int(state["index"])
	if index < 0 or index >= order.size():
		return ""
	var guest_id: String = String(order[index])
	return guest_id if Data.GUESTS.has(guest_id) else ""


static func is_night_over(state: Dictionary) -> bool:
	return current_guest(state).is_empty()


static func is_revealed(state: Dictionary, guest_id: String) -> bool:
	var revealed: Dictionary = state["revealed"]
	return bool(revealed.get(guest_id, false))


static func beats_needed(guest_id: String) -> int:
	if not Data.GUESTS.has(guest_id):
		return 0
	var guest: Dictionary = Data.GUESTS[guest_id]
	return int(guest["threshold"]) - int(guest["start"])


static func opener_for(guest_id: String, last_outcome: String) -> String:
	if not Data.GUESTS.has(guest_id):
		return START_NODE
	var guest: Dictionary = Data.GUESTS[guest_id]
	var openers: Dictionary = guest.get("openers", {})
	var nodes: Dictionary = guest["nodes"]
	if openers.has(last_outcome) and nodes.has(String(openers[last_outcome])):
		return String(openers[last_outcome])
	return START_NODE


## The player's last reply in this visit, shown above the guest's line. Empty for a new guest or a finished night.
static func echo_text(state: Dictionary) -> String:
	var reply: String = String(state.get("last_reply", ""))
	if reply.is_empty() or is_night_over(state):
		return ""
	return "You said: “" + reply + "”"


static func says(state: Dictionary) -> String:
	return String(_node(state).get("says", ""))


static func visible_text(state: Dictionary) -> String:
	var shown: int = int(floor(float(state["typed"])))
	return says(state).substr(0, shown)


static func hint(state: Dictionary) -> String:
	var streak: int = int(state.get("streak", 0))
	if streak >= PLAIN_HINT_AFTER:
		return Copy.HINT_PLAIN
	if streak >= TRACK_HINT_AFTER:
		return Copy.HINT_TRACK
	if streak >= HINT_AFTER:
		return Copy.HINT_QUESTION
	return ""


## Replies in a fixed per-beat order. The order is a shuffle seeded by guest id and node id,
## so it is the same on every visit and after every reload, and position never reveals the kind.
## "kind" is returned for the rules and tests only; the UI must not show it.
static func options(state: Dictionary) -> Array:
	var result: Array = []
	if not _can_act(state):
		return result
	for raw in ordered_options(current_guest(state), String(state["node"]), _node(state).get("options", [])):
		var option: Dictionary = raw
		result.append({"id": option["id"], "text": option["text"], "kind": option["kind"]})
	return result


static func ordered_options(guest_id: String, node_id: String, raw_options: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(guest_id, node_id)
	var out: Array = raw_options.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var held: Variant = out[i]
		out[i] = out[j]
		out[j] = held
	return out


static func seed_for(guest_id: String, node_id: String) -> int:
	var h: int = 5381
	for code in (guest_id + "/" + node_id).to_utf8_buffer():
		h = (h * 33 + int(code)) & 0x7fffffff
	return h


static func choose(state: Dictionary, option_id: String) -> Dictionary:
	var option: Dictionary = _find_option(state, option_id)
	if option.is_empty():
		return {"ok": false, "state": state}
	var next: Dictionary = state.duplicate(true)
	var shift: int = int(option["shift"])
	if String(option["kind"]) == "react" and int(next["calm"]) > 0:
		next["calm"] = int(next["calm"]) - 1
		shift = 0
	next["openness"] = int(next["openness"]) + shift
	next["beats"] = int(next["beats"]) + 1
	next["last_reply"] = String(option["text"])
	var target: String = String(option["next"])
	if int(next["openness"]) >= _threshold(next):
		target = "reveal"
	elif int(next["openness"]) <= STORM_AT:
		target = "storm"
	elif int(next["beats"]) >= MAX_BEATS:
		target = "leave"
	return _move(next, target)


static func pour_tea(state: Dictionary) -> Dictionary:
	if not _can_act(state):
		return {"ok": false, "state": state}
	var next: Dictionary = state.duplicate(true)
	next["calm"] = mini(CALM_MAX, int(next["calm"]) + 1)
	next["tea"] = int(next["tea"]) + 1
	var notes: Array = Data.TEA_NOTES
	next["note"] = String(notes[(int(next["tea"]) - 1) % notes.size()])
	return {"ok": true, "state": next}


static func next_guest(state: Dictionary) -> Dictionary:
	if String(state["phase"]) != "done":
		return {"ok": false, "state": state}
	var next: Dictionary = state.duplicate(true)
	next["index"] = int(next["index"]) + 1
	return {"ok": true, "state": _enter_guest(next)}


static func step(state: Dictionary, dt: float, pace: String) -> Dictionary:
	var length: float = float(says(state).length())
	var typed: float = float(state["typed"])
	if not is_finite(dt) or dt <= 0.0 or typed >= length:
		return state
	var rate: float = float(TYPE_RATE.get(pace, TYPE_RATE["normal"]))
	var next: Dictionary = state.duplicate(true)
	next["typed"] = minf(length, typed + minf(dt, MAX_STEP) * rate)
	return next


static func skip_typing(state: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	next["typed"] = float(says(state).length())
	return next


static func _fresh(order: Array, night: int, revealed: Dictionary, memory: Dictionary, streak: int) -> Dictionary:
	var state: Dictionary = {
		"order": order.duplicate(),
		"index": 0,
		"night": night,
		"phase": "talking",
		"node": "",
		"openness": 0,
		"beats": 0,
		"calm": 0,
		"outcome": "",
		"typed": 0.0,
		"tea": 0,
		"note": "",
		"last_reply": "",
		"ledger": [],
		"revealed": revealed.duplicate(),
		"memory": memory.duplicate(),
		"streak": streak,
	}
	return _enter_guest(state)


static func _enter_guest(state: Dictionary) -> Dictionary:
	var guest_id: String = current_guest(state)
	state["phase"] = "talking"
	state["beats"] = 0
	state["calm"] = 0
	state["outcome"] = ""
	state["typed"] = 0.0
	state["note"] = ""
	state["last_reply"] = ""
	if guest_id.is_empty():
		state["node"] = ""
		state["openness"] = 0
		return state
	var memory: Dictionary = state["memory"]
	state["node"] = opener_for(guest_id, String(memory.get(guest_id, "")))
	state["openness"] = int(Data.GUESTS[guest_id]["start"])
	return state


static func _move(state: Dictionary, node_id: String) -> Dictionary:
	state["node"] = node_id
	state["typed"] = 0.0
	var node: Dictionary = _node(state)
	if node.has("ending"):
		_finish(state, node)
	return {"ok": true, "state": state}


static func _finish(state: Dictionary, node: Dictionary) -> void:
	var guest_id: String = current_guest(state)
	var outcome: String = String(node["ending"])
	state["phase"] = "done"
	state["outcome"] = outcome
	var ledger: Array = state["ledger"]
	ledger.append({"guest": guest_id, "outcome": outcome, "line": String(node["ledger"])})
	var memory: Dictionary = state["memory"]
	memory[guest_id] = outcome
	state["streak"] = 0 if outcome == "revealed" else int(state["streak"]) + 1
	if outcome == "revealed":
		var revealed: Dictionary = state["revealed"]
		revealed[guest_id] = true


static func _clean_ledger(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) == TYPE_DICTIONARY and Data.GUESTS.has(String(entry.get("guest", ""))) \
				and OUTCOMES.has(String(entry.get("outcome", ""))):
			out.append({"guest": String(entry["guest"]), "outcome": String(entry["outcome"]), "line": String(entry.get("line", ""))})
	return out


static func _can_act(state: Dictionary) -> bool:
	return String(state["phase"]) == "talking" and not is_night_over(state)


static func _guest(state: Dictionary) -> Dictionary:
	var guest_id: String = current_guest(state)
	if guest_id.is_empty():
		return {}
	return Data.GUESTS[guest_id]


static func _threshold(state: Dictionary) -> int:
	var guest: Dictionary = _guest(state)
	if guest.is_empty():
		return 999
	return int(guest["threshold"])


static func _node(state: Dictionary) -> Dictionary:
	var guest: Dictionary = _guest(state)
	if guest.is_empty():
		return {}
	var nodes: Dictionary = guest["nodes"]
	var node_id: String = String(state["node"])
	if not nodes.has(node_id):
		return {}
	return nodes[node_id]


static func _find_option(state: Dictionary, option_id: String) -> Dictionary:
	if not _can_act(state):
		return {}
	for raw in _node(state).get("options", []):
		var option: Dictionary = raw
		if String(option["id"]) == option_id:
			return option
	return {}
