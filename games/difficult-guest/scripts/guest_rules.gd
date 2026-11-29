extends RefCounted
## Pure rules for The Difficult Guest. No scene, input or clock dependencies.
## Dialogue lives in guests.gd; this file moves the graph and the openness meter.
## Every function returns new state; invalid input returns ok=false with the state unchanged.

const Data = preload("res://scripts/guests.gd")

const START_NODE: String = "open"
const STORM_AT: int = -3
const MAX_BEATS: int = 8
const CALM_MAX: int = 1
const MAX_STEP: float = 0.25
const TYPE_RATE: Dictionary = {"slow": 16.0, "normal": 36.0}


static func new_night(seed_value: int, revealed: Dictionary = {}) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var order: Array = []
    for group in Data.GROUP_ORDER:
        var members: Array = []
        for guest_id in Data.IDS:
            if String(Data.GUESTS[guest_id]["group"]) == String(group):
                members.append(guest_id)
        order.append_array(_shuffled(members, rng))
    return _fresh(order, revealed)


static func solo_state(guest_id: String, revealed: Dictionary = {}) -> Dictionary:
    if not Data.GUESTS.has(guest_id):
        return _fresh([], revealed)
    return _fresh([guest_id], revealed)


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


static func says(state: Dictionary) -> String:
    return String(_node(state).get("says", ""))


static func visible_text(state: Dictionary) -> String:
    var shown: int = int(floor(float(state["typed"])))
    return says(state).substr(0, shown)


static func options(state: Dictionary) -> Array:
    var result: Array = []
    if not _can_act(state):
        return result
    for raw in _node(state).get("options", []):
        var option: Dictionary = raw
        result.append({"id": option["id"], "text": option["text"], "kind": option["kind"]})
    return result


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


static func _fresh(order: Array, revealed: Dictionary) -> Dictionary:
    var state: Dictionary = {
        "order": order.duplicate(),
        "index": 0,
        "phase": "talking",
        "node": "",
        "openness": 0,
        "beats": 0,
        "calm": 0,
        "outcome": "",
        "typed": 0.0,
        "tea": 0,
        "note": "",
        "ledger": [],
        "revealed": revealed.duplicate(),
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
    state["node"] = START_NODE if not guest_id.is_empty() else ""
    state["openness"] = int(Data.GUESTS[guest_id]["start"]) if not guest_id.is_empty() else 0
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
    if outcome == "revealed":
        var revealed: Dictionary = state["revealed"]
        revealed[guest_id] = true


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


static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
    var out: Array = items.duplicate()
    for i in range(out.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var held: Variant = out[i]
        out[i] = out[j]
        out[j] = held
    return out
