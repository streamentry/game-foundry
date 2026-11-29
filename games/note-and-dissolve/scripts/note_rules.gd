extends RefCounted
## Pure rules for Note & Dissolve. No scene, input or OS time.
## Time advances only through step(dt). Invalid actions return ok=false and
## leave the state untouched. Thoughts are kept in id order, so index 0 is oldest.
##
## Core rule: grabbing or striking a thought splits it in two (more thoughts,
## more chances for clutter). Noting it while it is inside the ring dissolves it.
## A session is clear only when every thought has left the board with the centre
## still empty (zero clutter).

const Catalog = preload("res://scripts/note_catalog.gd")

const PACE_SLOW: int = 0
const PACE_NORMAL: int = 1
const CLUTTER_LIMIT: int = 5
const EDGE_RADIUS: float = 200.0
const CENTRE_RADIUS: float = 24.0
## Normal is always faster than Slow for the same session: more drift, shorter gaps.
const NORMAL_SPEED_FACTOR: float = 1.7
const NORMAL_GAP_FACTOR: float = 1.45
const FIRST_SPAWN: float = 1.5
const MAX_STEP: float = 0.25
const MAX_GENERATION: int = 2
const SPLIT_SPREAD: float = 0.28
const HELD_PER_GRAB: float = 30.0
const HELD_DRAIN_PER_SECOND: float = 12.0
## Hints: after this many failed attempts at one session a question appears;
## after PLAIN_HINT_AFTER_FAILS a plainer hint replaces it.
const HINT_AFTER_FAILS: int = 2
const PLAIN_HINT_AFTER_FAILS: int = 3


static func new_session(params: Dictionary, pace: int) -> Dictionary:
    var chosen: int = pace if pace in [PACE_SLOW, PACE_NORMAL] else PACE_NORMAL
    var rng_seed: int = int(params["seed"])
    return {
        "seed": rng_seed,
        "pace": chosen,
        "speed": speed_for(params, chosen),
        "gap": gap_for(params, chosen),
        "ring": float(params["ring"]),
        "elapsed": 0.0,
        "schedule": _build_schedule(params, rng_seed, chosen),
        "next": 0,
        "thoughts": [],
        "next_id": 1,
        "created": 0,
        "clutter": 0,
        "dissolved": 0,
        "held": 0.0,
    }


## Rebuilds an in-progress session from validated saved fields (see progress.gd).
static func resume(params: Dictionary, pace: int, saved: Dictionary) -> Dictionary:
    var state: Dictionary = new_session(params, pace)
    state["elapsed"] = float(saved["elapsed"])
    state["next"] = int(saved["next"])
    state["next_id"] = int(saved["next_id"])
    state["created"] = int(saved["created"])
    state["clutter"] = int(saved["clutter"])
    state["dissolved"] = int(saved["dissolved"])
    state["held"] = float(saved["held"])
    var thoughts: Array = []
    for raw in saved["thoughts"]:
        var thought: Dictionary = raw
        thoughts.append({
            "id": int(thought["id"]),
            "label": String(thought["label"]),
            "gen": int(thought["gen"]),
            "angle": float(thought["angle"]),
            "radius": float(thought["radius"]),
        })
    state["thoughts"] = thoughts
    return state


static func speed_for(params: Dictionary, pace: int) -> float:
    var base: float = float(params["speed"])
    return base if pace == PACE_SLOW else base * NORMAL_SPEED_FACTOR


static func gap_for(params: Dictionary, pace: int) -> float:
    var base: float = float(params["gap"])
    return base if pace == PACE_SLOW else base / NORMAL_GAP_FACTOR


static func _build_schedule(params: Dictionary, rng_seed: int, pace: int) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = rng_seed
    var labels: Array = params["labels"]
    var weights: Dictionary = params["weights"]
    var every: int = int(params["neutral_every"])
    var burst: int = maxi(1, int(params.get("burst", 1)))
    var neutral: String = Catalog.first_of_group(labels, Catalog.GROUP_NEUTRAL)
    var gap: float = gap_for(params, pace)
    var schedule: Array = []
    var at: float = FIRST_SPAWN
    var n: int = 0
    for k in range(int(params["waves"])):
        # A wave: `burst` thoughts that arrive at the same moment.
        for j in range(burst):
            # RNG use does not depend on pace, so one seed gives the same thoughts at either pace.
            var label: String = _pick_label(rng, labels, weights)
            if every > 0 and neutral != "" and n % every == every / 2:
                label = neutral
            var angle: float = rng.randf() * TAU
            schedule.append({"at": at, "label": label, "angle": angle})
            n += 1
        at += gap * rng.randf_range(0.85, 1.15)
    return schedule


static func _pick_label(rng: RandomNumberGenerator, labels: Array, weights: Dictionary) -> String:
    var total: int = 0
    for label in labels:
        total += int(weights.get(label, 0))
    if total <= 0:
        return String(labels[0])
    var roll: int = rng.randi_range(0, total - 1)
    for label in labels:
        roll -= int(weights.get(label, 0))
        if roll < 0:
            return String(label)
    return String(labels[0])


# --- Queries -----------------------------------------------------------------

## Every thought has arrived and left the board.
static func is_done(state: Dictionary) -> bool:
    return _all_arrived(state) and (state["thoughts"] as Array).is_empty()


static func is_over(state: Dictionary) -> bool:
    return int(state["clutter"]) >= CLUTTER_LIMIT or is_done(state)


static func is_clear(state: Dictionary) -> bool:
    return is_done(state) and int(state["clutter"]) == 0


static func remaining_to_arrive(state: Dictionary) -> int:
    var schedule: Array = state["schedule"]
    return schedule.size() - int(state["next"])


static func on_screen_count(state: Dictionary) -> int:
    var thoughts: Array = state["thoughts"]
    return thoughts.size()


static func in_ring(thought: Dictionary, ring: float) -> bool:
    var radius: float = float(thought["radius"])
    return radius <= ring and radius > CENTRE_RADIUS


static func ring_thoughts(state: Dictionary) -> Array:
    var found: Array = []
    var thoughts: Array = state["thoughts"]
    var ring: float = float(state["ring"])
    for thought in thoughts:
        if in_ring(thought, ring):
            found.append(thought)
    return found


static func group_counts(state: Dictionary) -> Dictionary:
    var counts: Dictionary = {Catalog.GROUP_CRAVING: 0, Catalog.GROUP_AVERSION: 0, Catalog.GROUP_NEUTRAL: 0}
    var thoughts: Array = state["thoughts"]
    for thought in thoughts:
        var group: String = Catalog.group_of(String(thought["label"]))
        counts[group] = int(counts[group]) + 1
    return counts


static func _all_arrived(state: Dictionary) -> bool:
    var schedule: Array = state["schedule"]
    return int(state["next"]) >= schedule.size()


# --- Time --------------------------------------------------------------------

## Advances the session by dt seconds (clamped to MAX_STEP). Returns false and
## changes nothing when the session has ended or dt is not a positive number.
static func step(state: Dictionary, dt: float) -> bool:
    if is_over(state) or not is_finite(dt) or dt <= 0.0:
        return false
    var h: float = minf(dt, MAX_STEP)
    state["elapsed"] = float(state["elapsed"]) + h
    _spawn_due(state)
    _drift(state, h)
    state["held"] = maxf(0.0, float(state["held"]) - HELD_DRAIN_PER_SECOND * h)
    return true


static func _spawn_due(state: Dictionary) -> void:
    var schedule: Array = state["schedule"]
    var now: float = float(state["elapsed"])
    while int(state["next"]) < schedule.size():
        var entry: Dictionary = schedule[int(state["next"])]
        if float(entry["at"]) > now:
            return
        _add(state, String(entry["label"]), 0, float(entry["angle"]), EDGE_RADIUS)
        state["next"] = int(state["next"]) + 1


static func _drift(state: Dictionary, h: float) -> void:
    var speed: float = float(state["speed"])
    var kept: Array = []
    var thoughts: Array = state["thoughts"]
    for thought in thoughts:
        thought["radius"] = float(thought["radius"]) - speed * h
        if float(thought["radius"]) <= CENTRE_RADIUS:
            state["clutter"] = int(state["clutter"]) + 1
        else:
            kept.append(thought)
    state["thoughts"] = kept


# --- Player verbs ------------------------------------------------------------

## NOTE: dissolve the oldest thought of this label that is inside the ring.
static func note(state: Dictionary, label: String) -> Dictionary:
    if is_over(state):
        return _refuse(state, "The session has ended.")
    if not Catalog.is_known(label):
        return _refuse(state, "Unknown label.")
    var thoughts: Array = state["thoughts"]
    var ring: float = float(state["ring"])
    for index in range(thoughts.size()):
        var thought: Dictionary = thoughts[index]
        if String(thought["label"]) == label and in_ring(thought, ring):
            thoughts.remove_at(index)
            state["dissolved"] = int(state["dissolved"]) + 1
            return _result(state, true, int(thought["id"]), "")
    return _refuse(state, "Nothing labelled %s is in the ring." % Catalog.text_of(label))


## GRAB: only golden cravings. Splits the thought and adds a fading number.
static func grab(state: Dictionary, id: int) -> Dictionary:
    return _react(state, id, Catalog.GROUP_CRAVING, true)


## STRIKE: only red aversions. Splits the thought.
static func strike(state: Dictionary, id: int) -> Dictionary:
    return _react(state, id, Catalog.GROUP_AVERSION, false)


static func _react(state: Dictionary, id: int, group: String, grabbing: bool) -> Dictionary:
    if is_over(state):
        return _refuse(state, "The session has ended.")
    var thoughts: Array = state["thoughts"]
    var index: int = _index_of(thoughts, id)
    if index < 0:
        return _refuse(state, "That thought is no longer on screen.")
    var parent: Dictionary = thoughts[index]
    if Catalog.group_of(String(parent["label"])) != group:
        var verb: String = "grabbed" if grabbing else "struck"
        return _refuse(state, "This thought cannot be %s." % verb)
    thoughts.remove_at(index)
    var splits: bool = int(parent["gen"]) < MAX_GENERATION
    if splits:
        _split(state, parent)
    if grabbing:
        state["held"] = float(state["held"]) + HELD_PER_GRAB
    var result: Dictionary = _result(state, true, -1, "")
    result["split"] = splits
    return result


static func _split(state: Dictionary, parent: Dictionary) -> void:
    for side in [-1.0, 1.0]:
        var angle: float = float(parent["angle"]) + float(side) * SPLIT_SPREAD
        _add(state, String(parent["label"]), int(parent["gen"]) + 1, angle, float(parent["radius"]))


static func _add(state: Dictionary, label: String, generation: int, angle: float, radius: float) -> void:
    var thoughts: Array = state["thoughts"]
    thoughts.append({
        "id": int(state["next_id"]),
        "label": label,
        "gen": generation,
        "angle": angle,
        "radius": radius,
    })
    state["next_id"] = int(state["next_id"]) + 1
    state["created"] = int(state["created"]) + 1


static func _index_of(thoughts: Array, id: int) -> int:
    for index in range(thoughts.size()):
        var thought: Dictionary = thoughts[index]
        if int(thought["id"]) == id:
            return index
    return -1


static func _result(state: Dictionary, ok: bool, dissolved_id: int, reason: String) -> Dictionary:
    return {
        "ok": ok,
        "dissolved_id": dissolved_id,
        "split": false,
        "reason": reason,
        "state": state,
    }


static func _refuse(state: Dictionary, reason: String) -> Dictionary:
    return _result(state, false, -1, reason)
