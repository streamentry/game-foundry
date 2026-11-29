extends SceneTree
## Rules checks for Note & Dissolve: catalog, invalid input, reactive verbs, noting,
## drift, end states, the twist on 10 seeds (per seed) and determinism.
## Run with --script; exits 0 only if all pass.

const Catalog = preload("res://scripts/note_catalog.gd")
const Rules = preload("res://scripts/note_rules.gd")
const Sessions = preload("res://scripts/sessions.gd")
const Policies = preload("res://tests/policies.gd")

const TEST_SEED: int = 20261129
const TICK: float = 0.1
const SEED_COUNT: int = 10

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    _check_catalog()
    _check_invalid_input()
    _check_reactive_verbs()
    _check_noting()
    _check_drift_and_spawn()
    _check_session_end()
    _check_twist_per_seed()
    _check_determinism()
    print("Note & Dissolve rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


# --- Helpers -----------------------------------------------------------------

func _thought(id: int, label: String, generation: int, angle: float, radius: float) -> Dictionary:
    return {"id": id, "label": label, "gen": generation, "angle": angle, "radius": radius}


## A session with hand-placed thoughts, a 96 px ring and no pending arrivals.
func _hand_built(pace: int, thoughts: Array) -> Dictionary:
    var state: Dictionary = Rules.new_session(Sessions.session(0), pace)
    state["thoughts"] = thoughts
    state["ring"] = 96.0
    state["next"] = (state["schedule"] as Array).size()
    state["next_id"] = 100
    return state


func _snapshot(state: Dictionary) -> String:
    return JSON.stringify(state)


func _first_in_group(state: Dictionary, group: String) -> Dictionary:
    for thought in state["thoughts"]:
        if Catalog.group_of(String(thought["label"])) == group:
            return thought
    return {}


# --- Checks ------------------------------------------------------------------

func _check_catalog() -> void:
    expect(Catalog.ALL.size() == 5, "five labels exist")
    var shapes: Dictionary = {}
    var cravings: int = 0
    var aversions: int = 0
    var neutral: int = 0
    for label in Catalog.ALL:
        shapes[Catalog.shape_of(String(label))] = true
        var group: String = Catalog.group_of(String(label))
        if group == Catalog.GROUP_CRAVING:
            cravings += 1
        elif group == Catalog.GROUP_AVERSION:
            aversions += 1
        elif group == Catalog.GROUP_NEUTRAL:
            neutral += 1
    expect(shapes.size() == 5, "every label has its own shape")
    expect(cravings == 2 and aversions == 2 and neutral == 1, "two cravings, two aversions, one neutral")
    expect(Catalog.group_of("joy") == "" and not Catalog.is_known("joy"), "unknown label has no group")
    expect(Catalog.ORDER[0] == Catalog.REMEMBERING, "neutral label joins first")


func _check_invalid_input() -> void:
    var state: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(7, Catalog.ANGER, 0, 0.0, 60.0)])
    var before: String = _snapshot(state)
    expect(not Rules.note(state, "joy")["ok"], "unknown label refused")
    expect(not Rules.grab(state, 999)["ok"], "grab of missing id refused")
    expect(not Rules.strike(state, 999)["ok"], "strike of missing id refused")
    expect(_snapshot(state) == before, "refused input leaves state unchanged")
    expect(not Rules.step(state, 0.0) and not Rules.step(state, -1.0) and not Rules.step(state, NAN),
        "zero, negative and NaN time do not advance")
    expect(_snapshot(state) == before, "rejected time leaves state unchanged")
    var odd: Dictionary = Rules.new_session(Sessions.session(0), 7)
    expect(int(odd["pace"]) == Rules.PACE_NORMAL, "unknown pace falls back to Normal")


func _check_reactive_verbs() -> void:
    var craving: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.WANTING, 0, 0.5, 150.0)])
    var before: int = Rules.on_screen_count(craving)
    expect(Rules.grab(craving, 1)["ok"], "grab a golden craving")
    expect(Rules.on_screen_count(craving) == before + 1, "grabbing increases thought count by one")
    expect(int(craving["created"]) == 2 and int(craving["dissolved"]) == 0, "grab creates children, dissolves nothing")
    expect(float(craving["held"]) == Rules.HELD_PER_GRAB, "grab adds the fading held number")
    var children: Array = craving["thoughts"]
    expect(children.size() == 2 and String(children[0]["label"]) == Catalog.WANTING
        and int(children[0]["gen"]) == 1, "grab splits into two smaller cravings of the same kind")
    expect(absf(float(children[0]["angle"]) - (0.5 - Rules.SPLIT_SPREAD)) < 0.0001
        and absf(float(children[1]["angle"]) - (0.5 + Rules.SPLIT_SPREAD)) < 0.0001,
        "split children fan out either side of the parent")

    var aversion: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(2, Catalog.WORRY, 0, 1.0, 150.0)])
    expect(Rules.strike(aversion, 2)["ok"], "strike a red aversion")
    expect(Rules.on_screen_count(aversion) == 2, "striking increases thought count by one")
    expect(float(aversion["held"]) == 0.0, "strike adds no held number")

    var wrong_way: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(4, Catalog.ANGER, 0, 0.0, 150.0)])
    var snap: String = _snapshot(wrong_way)
    expect(not Rules.grab(wrong_way, 4)["ok"], "cannot grab a red aversion")
    expect(_snapshot(wrong_way) == snap, "refused grab leaves state unchanged")

    var neutral: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(6, Catalog.REMEMBERING, 0, 0.0, 150.0)])
    snap = _snapshot(neutral)
    expect(not Rules.strike(neutral, 6)["ok"] and not Rules.grab(neutral, 6)["ok"],
        "neutral remembering cannot be grabbed or struck")
    expect(_snapshot(neutral) == snap, "refused neutral verbs leave state unchanged")

    var last_gen: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(8, Catalog.ANGER, Rules.MAX_GENERATION, 0.0, 150.0)])
    Rules.strike(last_gen, 8)
    expect(Rules.on_screen_count(last_gen) == 0, "smallest echo ends when struck (no further split)")
    expect(int(last_gen["dissolved"]) == 0, "reacting never counts as noting")


func _check_noting() -> void:
    var ring_one: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(9, Catalog.ANGER, 0, 0.0, 60.0)])
    var snap: String = _snapshot(ring_one)
    expect(not Rules.note(ring_one, Catalog.WORRY)["ok"], "wrong label does nothing")
    expect(_snapshot(ring_one) == snap, "wrong label leaves state unchanged")

    var outside: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(10, Catalog.ANGER, 0, 0.0, 150.0)])
    expect(not Rules.note(outside, Catalog.ANGER)["ok"], "thought outside the ring cannot be noted")

    var correct: Dictionary = Rules.note(ring_one, Catalog.ANGER)
    expect(correct["ok"] and int(correct["dissolved_id"]) == 9, "correct label in ring dissolves that thought")
    expect(int(ring_one["dissolved"]) == 1 and Rules.on_screen_count(ring_one) == 0, "noting is counted and removes the thought")

    var pair: Dictionary = _hand_built(Rules.PACE_NORMAL, [
        _thought(5, Catalog.PLANNING, 0, 0.0, 70.0),
        _thought(9, Catalog.PLANNING, 0, 1.0, 40.0),
    ])
    expect(int(Rules.note(pair, Catalog.PLANNING)["dissolved_id"]) == 5, "oldest matching thought is noted first")

    var ids: Array = []
    for thought in Rules.ring_thoughts(_hand_built(Rules.PACE_NORMAL, [
        _thought(2, Catalog.WANTING, 0, 0.0, 60.0),
        _thought(3, Catalog.ANGER, 0, 0.0, 180.0),
        _thought(4, Catalog.REMEMBERING, 0, 0.0, 30.0),
    ])):
        ids.append(int(thought["id"]))
    expect(ids == [2, 4], "ring query returns only in-ring thoughts, oldest first")


func _check_drift_and_spawn() -> void:
    var params: Dictionary = Sessions.session(10)
    var slow: Dictionary = Rules.new_session(params, Rules.PACE_SLOW)
    var normal: Dictionary = Rules.new_session(params, Rules.PACE_NORMAL)
    expect(float(normal["speed"]) > float(slow["speed"]), "Normal drifts faster than Slow")
    expect(float(normal["gap"]) < float(slow["gap"]), "Normal arrives sooner than Slow")
    var before: float = float(slow["elapsed"])
    Rules.step(slow, 99.0)
    expect(absf(float(slow["elapsed"]) - before - Rules.MAX_STEP) < 0.0001, "very long frames are clamped to one step")

    var drifting: Dictionary = _hand_built(Rules.PACE_SLOW, [_thought(1, Catalog.WANTING, 0, 0.0, 180.0)])
    drifting["speed"] = 11.0
    Rules.step(drifting, Rules.MAX_STEP)
    expect(absf(float((drifting["thoughts"] as Array)[0]["radius"]) - (180.0 - 11.0 * Rules.MAX_STEP)) < 0.0001,
        "a thought moves inward by speed times time")

    var arriving: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.REMEMBERING, 0, 0.0, 25.0)])
    Rules.step(arriving, 0.25)
    expect(int(arriving["clutter"]) == 1 and Rules.on_screen_count(arriving) == 0,
        "a thought reaching the centre unnamed adds clutter and leaves")


func _check_session_end() -> void:
    var nearly_full: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.REMEMBERING, 0, 0.0, 25.0)])
    nearly_full["clutter"] = Rules.CLUTTER_LIMIT - 1
    Rules.step(nearly_full, 0.25)
    expect(Rules.is_over(nearly_full) and not Rules.is_clear(nearly_full), "full clutter ends the session as a failure")
    var snap: String = _snapshot(nearly_full)
    expect(not Rules.step(nearly_full, 0.1), "ended session does not advance")
    expect(not Rules.grab(nearly_full, 2)["ok"] and not Rules.note(nearly_full, Catalog.ANGER)["ok"],
        "ended session refuses verbs")
    expect(_snapshot(nearly_full) == snap, "ended session stays unchanged")

    var leaked_once: Dictionary = _hand_built(Rules.PACE_SLOW, [])
    leaked_once["clutter"] = 1
    expect(Rules.is_over(leaked_once) and not Rules.is_clear(leaked_once),
        "an empty board with any clutter is over but not clear")
    var empty_done: Dictionary = _hand_built(Rules.PACE_SLOW, [])
    expect(Rules.is_clear(empty_done), "empty board, nothing left, no clutter is clear")
    expect(not Rules.is_clear(Rules.new_session(Sessions.session(0), Rules.PACE_SLOW)),
        "a fresh session is not clear")


## The twist, per seed: noting clears; grabbing, striking, both or doing nothing does not.
func _check_twist_per_seed() -> void:
    for k in range(SEED_COUNT):
        var params: Dictionary = Sessions.session(k * 5)
        params["seed"] = 500 + k
        var noted: Dictionary = Policies.summary(Policies.play(params, Rules.PACE_SLOW, Policies.NOTE))
        expect(bool(noted["clear"]) and int(noted["clutter"]) == 0,
            "seed %d: noting clears with zero clutter" % (500 + k))
        for policy in Policies.TWIST_POLICIES:
            var result: Dictionary = Policies.summary(Policies.play(params, Rules.PACE_SLOW, policy))
            expect(not bool(result["clear"]) and int(result["clutter"]) > int(noted["clutter"]),
                "seed %d: %s does not clear and ends with more clutter" % [500 + k, policy])


func _check_determinism() -> void:
    var params: Dictionary = Sessions.session(3)
    var first: Dictionary = Policies.play(params, Rules.PACE_SLOW, Policies.GRASP)
    var second: Dictionary = Policies.play(params, Rules.PACE_SLOW, Policies.GRASP)
    expect(_snapshot(first) == _snapshot(second), "same seed and policy give identical sessions")
    var at_slow: Array = []
    var at_normal: Array = []
    var other: Dictionary = params.duplicate()
    other["seed"] = int(params["seed"]) + 1
    var other_labels: Array = []
    for entry in Rules.new_session(params, Rules.PACE_SLOW)["schedule"]:
        at_slow.append(entry["label"])
    for entry in Rules.new_session(params, Rules.PACE_NORMAL)["schedule"]:
        at_normal.append(entry["label"])
    for entry in Rules.new_session(other, Rules.PACE_SLOW)["schedule"]:
        other_labels.append(entry["label"])
    expect(at_slow == at_normal, "same seed brings the same thoughts at either pace")
    expect(at_slow != other_labels, "a different seed brings a different wave")
