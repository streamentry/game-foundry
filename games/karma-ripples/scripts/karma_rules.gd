extends RefCounted
## Ripples rules (MM-007): one deterministic 60-second village square.
## Pure logic: no nodes, input, clock or randomness. One tick = 0.5 s.
## Every public function returns a new state and never mutates its argument.

const Scenes = preload("res://scripts/karma_scenarios.gd")
const Grid = preload("res://scripts/karma_grid.gd")

const LOOP_TICKS: int = 120
const TICK_SECONDS: float = 0.5
const SNAP_RANGE: int = 2
const SNAP_COOLDOWN: int = 6
const STUCK_LIMIT: int = 3
const CALM_TICKS: int = 8
const WINDOW_TICKS: int = 16
const HELP_RANGE: int = 3
const DROP_TICKS: int = 4
const CALM_MAX: int = 1
const UPSET_AT: int = 4
const TENSION_MAX: int = 8
const INTENTION_EVENT: int = 0
const MOOD_CALM: int = 0
const MOOD_IRRITATED: int = 1
const MOOD_UPSET: int = 2
const MOOD_NAMES: Array = ["calm", "irritated", "upset"]
const KINDS: Array = ["patience", "hold_door", "hold_insult", "offer_help"]
const KIND_LABELS: Dictionary = {
	"patience": "Patience",
	"hold_door": "Hold the door",
	"hold_insult": "Hold back the insult",
	"offer_help": "Offer help",
}



## Starts a fresh scenario. Returns {} for an unknown index.
static func new_scenario(index: int) -> Dictionary:
	return from_scene(index, Scenes.scene(index))


## Starts a scenario from an explicit scene definition (used by tooling and tests).
static func from_scene(index: int, scene: Dictionary) -> Dictionary:
	if scene.is_empty():
		return {}
	var people: Array = []
	for raw in scene["villagers"]:
		people.append(_fresh_person(raw))
	return {
		"scenario": index,
		"title": scene["title"],
		"tick": 0,
		"finished": false,
		"walls": scene["walls"].duplicate(true),
		"villagers": people,
		"intention": {},
		"events": [],
	}


## Places the single intention. Rejected placements return ok=false and the
## untouched input state. Placement is only allowed before the loop starts.
static func place_intention(state: Dictionary, villager_id: String, kind: String, tick: int) -> Dictionary:
	var problem: String = _placement_problem(state, villager_id, kind, tick)
	if problem != "":
		return {"ok": false, "state": state, "error": problem}
	var next: Dictionary = state.duplicate(true)
	next["intention"] = {"villager": villager_id, "kind": kind, "tick": tick}
	var who: String = _name_of(next, villager_id)
	_emit(next, tick, "intention", villager_id, "", -1,
		"%s on %s at %.1f s" % [KIND_LABELS[kind], who, tick * TICK_SECONDS])
	return {"ok": true, "state": next, "error": ""}


## Advances exactly one tick. Finished or empty states are returned unchanged.
static func step(state: Dictionary) -> Dictionary:
	if state.is_empty() or bool(state["finished"]):
		return state
	var s: Dictionary = state.duplicate(true)
	_advance(s)
	return s


## Runs every remaining tick and returns the final state.
static func run(state: Dictionary) -> Dictionary:
	if state.is_empty() or bool(state["finished"]):
		return state
	var s: Dictionary = state.duplicate(true)
	while not bool(s["finished"]):
		_advance(s)
	return s


## Mutates a private copy by exactly one tick. Callers must own the dictionary.
static func _advance(s: Dictionary) -> void:
	var tick: int = int(s["tick"])
	for p in s["villagers"]:
		p["raised"] = false
	_start_effects(s, tick)
	for i in range(s["villagers"].size()):
		_act(s, i, tick)
	_settle(s, tick)
	s["tick"] = tick + 1
	s["finished"] = tick + 1 >= LOOP_TICKS


static func upset_count(state: Dictionary) -> int:
	var count: int = 0
	for p in state.get("villagers", []):
		if _mood(int(p["tension"])) == MOOD_UPSET:
			count += 1
	return count


static func mood_of(state: Dictionary, index: int) -> int:
	var people: Array = state.get("villagers", [])
	if index < 0 or index >= people.size():
		return MOOD_CALM
	return _mood(int(people[index]["tension"]))


static func event_log(state: Dictionary) -> Array:
	return state.get("events", []).duplicate(true)


## Cause -> effect lines, one per event that names an earlier cause.
static func chain_lines(state: Dictionary) -> Array:
	var events: Array = state.get("events", [])
	var lines: Array = []
	for e in events:
		var cause: int = int(e["cause"])
		if cause < 0 or cause >= events.size():
			continue
		var source: Dictionary = events[cause]
		lines.append("%s leads to %s" % [source["text"], e["text"]])
	return lines


static func index_of_cell(state: Dictionary, cell: Vector2i) -> int:
	return Grid.index_at(state, cell)


static func index_of(state: Dictionary, villager_id: String) -> int:
	var people: Array = state.get("villagers", [])
	for i in range(people.size()):
		if people[i]["id"] == villager_id:
			return i
	return -1


# --- placement -------------------------------------------------------------

static func _placement_problem(state: Dictionary, villager_id: String, kind: String, tick: int) -> String:
	if state.is_empty():
		return "no scenario loaded"
	if bool(state["finished"]) or int(state["tick"]) != 0:
		return "the loop has already started"
	if not (state["intention"] as Dictionary).is_empty():
		return "only one intention is allowed"
	if KINDS.find(kind) == -1:
		return "unknown intention"
	if index_of(state, villager_id) == -1:
		return "unknown villager"
	if tick < 0 or tick >= LOOP_TICKS:
		return "tick is outside the loop"
	return ""


# --- tick phases -------------------------------------------------------------

static func _start_effects(s: Dictionary, tick: int) -> void:
	var it: Dictionary = s["intention"]
	if it.is_empty() or int(it["tick"]) != tick:
		return
	var target: int = index_of(s, it["villager"])
	if it["kind"] == "patience":
		_shift(s, target, -2, INTENTION_EVENT)
		_emit(s, tick, "eased", it["villager"], "", INTENTION_EVENT,
			"%s waits, and the tension eases" % _name_at(s, target))
	elif it["kind"] == "offer_help":
		_offer_help(s, target, tick)


static func _offer_help(s: Dictionary, helper: int, tick: int) -> void:
	var people: Array = s["villagers"]
	var best: int = -1
	var best_distance: int = HELP_RANGE + 1
	for j in range(people.size()):
		if j == helper or (int(people[j]["tension"]) < 2 and int(people[j]["drop"]) == 0):
			continue
		var d: int = Grid.distance(Grid.cell_of(people[helper]), Grid.cell_of(people[j]))
		if d <= HELP_RANGE and d < best_distance:
			best = j
			best_distance = d
	if best == -1:
		_emit(s, tick, "help_none", people[helper]["id"], "", INTENTION_EVENT,
			"%s looks around, but nobody nearby needs help" % people[helper]["name"])
		return
	var dropped: bool = int(people[best]["drop"]) > 0
	people[best]["drop"] = 0
	var text: String = "%s helps %s pick up the letters" if dropped else "%s helps %s settle down"
	var hid: int = _emit(s, tick, "helped", people[helper]["id"], people[best]["id"], INTENTION_EVENT,
		text % [people[helper]["name"], people[best]["name"]])
	_shift(s, best, -2, hid)


static func _act(s: Dictionary, i: int, tick: int) -> void:
	var p: Dictionary = s["villagers"][i]
	if int(p["snap_cd"]) > 0:
		p["snap_cd"] = int(p["snap_cd"]) - 1
	if _try_snap(s, i, tick):
		return
	if int(p["drop"]) > 0:
		p["drop"] = int(p["drop"]) - 1
		return
	if int(p["wait"]) > 0:
		p["wait"] = int(p["wait"]) - 1
		return
	_walk(s, i, tick)


static func _try_snap(s: Dictionary, i: int, tick: int) -> bool:
	var p: Dictionary = s["villagers"][i]
	if int(p["snap_cd"]) > 0 or _mood(int(p["tension"])) != MOOD_UPSET:
		return false
	var t: int = _nearest_target(s, i)
	if t == -1:
		return false
	p["snap_cd"] = SNAP_COOLDOWN
	if _has_intention(s, p["id"], "hold_insult", tick):
		# Holding back a snap gives no calm: tension is unchanged and the calm timer keeps running as usual.
		_emit(s, tick, "held", p["id"], "", INTENTION_EVENT,
			"%s holds back the insult" % p["name"])
		return true
	var target: Dictionary = s["villagers"][t]
	var sid: int = _emit(s, tick, "snap", p["id"], target["id"], int(p["last_cause"]),
		"%s snaps at %s" % [p["name"], target["name"]])
	_shift(s, t, 2, sid)
	return true


static func _walk(s: Dictionary, i: int, tick: int) -> void:
	var p: Dictionary = s["villagers"][i]
	var route: Array = p["route"]
	var leg: int = int(p["leg"])
	if leg >= route.size():
		return
	var goal: Array = route[leg]
	var here: Vector2i = Grid.cell_of(p)
	var there: Vector2i = Vector2i(int(goal[0]), int(goal[1]))
	if here == there:
		p["wait"] = int(goal[2])
		p["leg"] = leg + 1
		return
	var next: Vector2i = Grid.toward(here, there)
	var occ: int = Grid.index_at(s, next)
	if occ == -1 and not Grid.is_wall(s, next):
		Grid.move_to(p, next)
		p["blocked"] = 0
		return
	# An anchored sitter (a fixed villager, such as one waiting with a full jug) cannot step aside.
	if occ != -1 and not bool(s["villagers"][occ].get("anchored", false)) and _has_intention(s, s["villagers"][occ]["id"], "hold_door", tick):
		var spot: Vector2i = Grid.free_near(s, next)
		if spot != Grid.NOWHERE:
			Grid.move_to(s["villagers"][occ], spot)
			_emit(s, tick, "aside", s["villagers"][occ]["id"], p["id"], INTENTION_EVENT,
				"%s steps aside for %s" % [s["villagers"][occ]["name"], p["name"]])
			Grid.move_to(p, next)
			p["blocked"] = 0
			return
	if occ != -1 and bool(p["rush"]) and not _has_intention(s, p["id"], "patience", tick):
		if _bump(s, occ, i, next, tick):
			return
	_blocked(s, i, occ, tick)


static func _bump(s: Dictionary, occ: int, mover: int, cell: Vector2i, tick: int) -> bool:
	var spot: Vector2i = Grid.free_near(s, cell)
	if spot == Grid.NOWHERE:
		return false
	var o: Dictionary = s["villagers"][occ]
	var p: Dictionary = s["villagers"][mover]
	var bid: int = _emit(s, tick, "bump", p["id"], o["id"], int(p["last_cause"]),
		"%s bumps %s" % [p["name"], o["name"]])
	Grid.move_to(o, spot)
	o["grievance"] = p["id"]
	_shift(s, occ, 2, bid)
	if bool(o["carries"]) and int(o["drop"]) == 0:
		o["drop"] = DROP_TICKS
		var did: int = _emit(s, tick, "dropped", o["id"], "", bid,
			"%s drops the letters" % o["name"])
		_shift(s, occ, 2, did)
	Grid.move_to(p, cell)
	p["blocked"] = 0
	return true


static func _blocked(s: Dictionary, i: int, occ: int, tick: int) -> void:
	var p: Dictionary = s["villagers"][i]
	if _has_intention(s, p["id"], "patience", tick):
		p["blocked"] = 0
		return
	p["blocked"] = int(p["blocked"]) + 1
	if int(p["blocked"]) < STUCK_LIMIT:
		return
	p["blocked"] = 0
	var cause: int = -1
	var text: String = "%s is stuck at the well" % p["name"]
	if occ != -1:
		cause = int(s["villagers"][occ]["last_cause"])
		text = "%s is stuck behind %s" % [p["name"], s["villagers"][occ]["name"]]
	var eid: int = _emit(s, tick, "stuck", p["id"], "", cause, text)
	_shift(s, i, 1, eid)


static func _settle(s: Dictionary, tick: int) -> void:
	for p in s["villagers"]:
		if not bool(p["raised"]):
			p["calm"] = int(p["calm"]) + 1
			if int(p["calm"]) >= CALM_TICKS:
				p["calm"] = 0
				if int(p["tension"]) > 0:
					p["tension"] = int(p["tension"]) - 1
		var mood: int = _mood(int(p["tension"]))
		if mood != int(p["mood_seen"]):
			var text: String = "%s settles" % p["name"]
			if mood > int(p["mood_seen"]):
				text = "%s is %s" % [p["name"], MOOD_NAMES[mood]]
			_emit(s, tick, "mood", p["id"], "", int(p["last_cause"]), text)
			p["mood_seen"] = mood


# --- helpers -----------------------------------------------------------------

static func _fresh_person(raw: Dictionary) -> Dictionary:
	var person: Dictionary = raw.duplicate(true)
	person["leg"] = 0
	person["wait"] = 0
	person["blocked"] = 0
	person["snap_cd"] = 0
	person["calm"] = 0
	person["drop"] = 0
	person["grievance"] = ""
	person["last_cause"] = -1
	person["raised"] = false
	person["mood_seen"] = _mood(int(person["tension"]))
	return person


static func _mood(tension: int) -> int:
	if tension >= UPSET_AT:
		return MOOD_UPSET
	if tension > CALM_MAX:
		return MOOD_IRRITATED
	return MOOD_CALM


static func _has_intention(s: Dictionary, villager_id: String, kind: String, tick: int) -> bool:
	var it: Dictionary = s["intention"]
	if it.is_empty() or it["villager"] != villager_id or it["kind"] != kind:
		return false
	var start: int = int(it["tick"])
	return tick >= start and tick < start + WINDOW_TICKS


static func _nearest_target(s: Dictionary, i: int) -> int:
	var people: Array = s["villagers"]
	var here: Vector2i = Grid.cell_of(people[i])
	var best: int = -1
	var best_distance: int = SNAP_RANGE + 1
	for j in range(people.size()):
		if j == i or people[j]["id"] == people[i]["grievance"]:
			continue
		var d: int = Grid.distance(here, Grid.cell_of(people[j]))
		if d <= SNAP_RANGE and d < best_distance:
			best = j
			best_distance = d
	return best


static func _shift(s: Dictionary, i: int, delta: int, cause: int) -> void:
	var p: Dictionary = s["villagers"][i]
	p["tension"] = clampi(int(p["tension"]) + delta, 0, TENSION_MAX)
	if delta > 0:
		p["raised"] = true
		p["calm"] = 0
		p["last_cause"] = cause


static func _emit(s: Dictionary, tick: int, kind: String, actor: String, target: String,
		cause: int, text: String) -> int:
	var events: Array = s["events"]
	var eid: int = events.size()
	events.append({
		"id": eid, "tick": tick, "kind": kind,
		"actor": actor, "target": target, "cause": cause, "text": text,
	})
	return eid


static func _name_of(state: Dictionary, villager_id: String) -> String:
	return _name_at(state, index_of(state, villager_id))


static func _name_at(state: Dictionary, index: int) -> String:
	if index < 0 or index >= state["villagers"].size():
		return "?"
	return str(state["villagers"][index]["name"])
