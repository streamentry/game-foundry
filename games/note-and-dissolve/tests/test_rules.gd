extends SceneTree
## Rules checks for Note & Dissolve: reactive verbs, noting, pace, end states,
## determinism and invalid input. Run with --script; exits 0 only if all pass.

const Catalog = preload("res://scripts/note_catalog.gd")
const Rules = preload("res://scripts/note_rules.gd")

const TEST_SEED: int = 20261129
const TICK: float = 0.1
const TAP_GAP: float = 0.5
const STEP_LIMIT: int = 6000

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
    _check_policies()
    _check_determinism()
    print("Note & Dissolve rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


# --- Helpers -----------------------------------------------------------------

func _thought(id: int, label: String, generation: int, angle: float, radius: float) -> Dictionary:
    return {"id": id, "label": label, "gen": generation, "angle": angle, "radius": radius}


## A session with hand-placed thoughts and no pending arrivals.
func _hand_built(pace: int, thoughts: Array) -> Dictionary:
    var state: Dictionary = Rules.new_session(TEST_SEED, pace)
    state["thoughts"] = thoughts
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


func _step_until_group(state: Dictionary, group: String) -> Dictionary:
    for i in range(STEP_LIMIT):
        var found: Dictionary = _first_in_group(state, group)
        if not found.is_empty():
            return found
        if not Rules.step(state, TICK):
            break
    return {}


func _act(state: Dictionary, policy: String) -> bool:
    if policy == "note":
        var ring: Array = Rules.ring_thoughts(state)
        if ring.is_empty():
            return false
        return bool(Rules.note(state, String(ring[0]["label"]))["ok"])
    if policy == "strike":
        var aversion: Dictionary = _first_in_group(state, Catalog.GROUP_AVERSION)
        if aversion.is_empty():
            return false
        return bool(Rules.strike(state, int(aversion["id"]))["ok"])
    if policy == "grasp":
        for thought in state["thoughts"]:
            var group: String = Catalog.group_of(String(thought["label"]))
            var id: int = int(thought["id"])
            if group == Catalog.GROUP_CRAVING:
                return bool(Rules.grab(state, id)["ok"])
            if group == Catalog.GROUP_AVERSION:
                return bool(Rules.strike(state, id)["ok"])
    return false


## Plays a whole session with one deliberate action per TAP_GAP seconds.
func _play(rng_seed: int, pace: int, policy: String) -> Dictionary:
    var state: Dictionary = Rules.new_session(rng_seed, pace)
    var cooldown: float = 0.0
    for i in range(STEP_LIMIT):
        if Rules.is_over(state) or Rules.is_clear(state):
            break
        Rules.step(state, TICK)
        cooldown -= TICK
        if cooldown <= 0.0 and _act(state, policy):
            cooldown = TAP_GAP
    return state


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


func _check_invalid_input() -> void:
    var state: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(7, Catalog.ANGER, 0, 0.0, 60.0)])
    var before: String = _snapshot(state)
    expect(not Rules.note(state, "joy")["ok"], "unknown label refused")
    expect(_snapshot(state) == before, "unknown label leaves state unchanged")
    expect(not Rules.grab(state, 999)["ok"], "grab of missing id refused")
    expect(not Rules.strike(state, 999)["ok"], "strike of missing id refused")
    expect(_snapshot(state) == before, "missing id leaves state unchanged")
    expect(not Rules.step(state, 0.0) and not Rules.step(state, -1.0) and not Rules.step(state, NAN),
        "zero, negative and NaN time do not advance")
    expect(_snapshot(state) == before, "rejected time leaves state unchanged")
    var pace_check: Dictionary = Rules.new_session(TEST_SEED, 7)
    expect(int(pace_check["pace"]) == Rules.PACE_NORMAL, "unknown pace falls back to Normal")


func _check_reactive_verbs() -> void:
    var craving: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.WANTING, 0, 0.5, 150.0)])
    var before: int = Rules.on_screen_count(craving)
    var grabbed: Dictionary = Rules.grab(craving, 1)
    expect(grabbed["ok"], "grab a golden craving")
    expect(Rules.on_screen_count(craving) == before + 1, "grabbing increases thought count by one")
    expect(int(craving["created"]) == 2 and int(craving["dissolved"]) == 0, "grab creates a child, dissolves nothing")
    expect(float(craving["held"]) == Rules.HELD_PER_GRAB, "grab shows the fading held number")
    var children: Array = craving["thoughts"]
    expect(children.size() == 2 and String(children[0]["label"]) == Catalog.WANTING
        and int(children[0]["gen"]) == 1, "grab splits into two smaller cravings of the same kind")
    expect(absf(float(children[0]["angle"]) - (0.5 - Rules.SPLIT_SPREAD)) < 0.0001
        and absf(float(children[1]["angle"]) - (0.5 + Rules.SPLIT_SPREAD)) < 0.0001,
        "split children fan out either side of the parent")

    var aversion: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(2, Catalog.WORRY, 0, 1.0, 150.0)])
    expect(Rules.strike(aversion, 2)["ok"], "strike a red aversion")
    expect(Rules.on_screen_count(aversion) == 2, "striking increases thought count by one")
    expect(float(aversion["held"]) == 0.0, "strike shows no fading number")
    for child in aversion["thoughts"]:
        expect(String(child["label"]) == Catalog.WORRY, "strike children keep the aversion kind")

    var held: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(3, Catalog.PLANNING, 0, 0.0, 150.0)])
    Rules.grab(held, 3)
    for i in range(16):
        Rules.step(held, Rules.MAX_STEP)
    expect(float(held["held"]) == 0.0, "fading number drains to zero")

    var wrong_way: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(4, Catalog.ANGER, 0, 0.0, 150.0)])
    var snap: String = _snapshot(wrong_way)
    expect(not Rules.grab(wrong_way, 4)["ok"], "cannot grab a red aversion")
    expect(_snapshot(wrong_way) == snap, "refused grab leaves state unchanged")

    var craving_strike: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(5, Catalog.PLANNING, 0, 0.0, 150.0)])
    snap = _snapshot(craving_strike)
    expect(not Rules.strike(craving_strike, 5)["ok"], "cannot strike a golden craving")
    expect(_snapshot(craving_strike) == snap, "refused strike leaves state unchanged")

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
    expect(Rules.on_screen_count(ring_one) == 0, "noting decreases thought count")
    expect(int(ring_one["dissolved"]) == 1, "noting is counted as dissolved")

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
    var slow: Dictionary = _hand_built(Rules.PACE_SLOW, [_thought(1, Catalog.WANTING, 0, 0.0, 180.0)])
    var normal: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.WANTING, 0, 0.0, 180.0)])
    for i in range(4):
        Rules.step(slow, Rules.MAX_STEP)
        Rules.step(normal, Rules.MAX_STEP)
    var slow_radius: float = float((slow["thoughts"] as Array)[0]["radius"])
    var normal_radius: float = float((normal["thoughts"] as Array)[0]["radius"])
    expect(slow_radius > normal_radius, "Slow drifts more gently than Normal")
    expect(absf(slow_radius - (180.0 - float(Rules.SPEEDS[0]))) < 0.0001, "Slow speed matches the table")

    var fresh: Dictionary = Rules.new_session(TEST_SEED, Rules.PACE_SLOW)
    expect(Rules.on_screen_count(fresh) == 0 and Rules.remaining_to_arrive(fresh) == Rules.WAVE_SIZE,
        "new session starts empty with a full wave to come")
    var before_time: float = float(fresh["elapsed"])
    Rules.step(fresh, 99.0)
    expect(absf(float(fresh["elapsed"]) - before_time - Rules.MAX_STEP) < 0.0001,
        "very long frames are clamped to one step")
    expect(not _step_until_group(fresh, Catalog.GROUP_CRAVING).is_empty(),
        "a golden craving eventually arrives from the edge")
    expect(float((fresh["thoughts"] as Array)[0]["radius"]) <= Rules.EDGE_RADIUS,
        "arriving thoughts start at the courtyard edge and drift inward")

    var arriving: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.REMEMBERING, 0, 0.0, 25.0)])
    Rules.step(arriving, 0.25)
    expect(int(arriving["clutter"]) == 1 and Rules.on_screen_count(arriving) == 0,
        "a thought reaching the centre unnoticed adds clutter and leaves")


func _check_session_end() -> void:
    var nearly_full: Dictionary = _hand_built(Rules.PACE_NORMAL, [_thought(1, Catalog.REMEMBERING, 0, 0.0, 25.0)])
    nearly_full["clutter"] = Rules.CLUTTER_LIMIT - 1
    Rules.step(nearly_full, 0.25)
    expect(Rules.is_over(nearly_full) and not Rules.is_clear(nearly_full), "full clutter ends the session")
    var snap: String = _snapshot(nearly_full)
    expect(not Rules.step(nearly_full, 0.1), "ended session does not advance")
    expect(not Rules.grab(nearly_full, 2)["ok"] and not Rules.note(nearly_full, Catalog.ANGER)["ok"],
        "ended session refuses verbs")
    expect(_snapshot(nearly_full) == snap, "ended session stays unchanged")

    var empty_done: Dictionary = _hand_built(Rules.PACE_SLOW, [])
    expect(Rules.is_clear(empty_done) and not Rules.is_over(empty_done), "empty wave with nothing left is clear")
    expect(not Rules.note(empty_done, Catalog.ANGER)["ok"], "cleared session refuses notes")
    expect(not Rules.is_clear(Rules.new_session(TEST_SEED, Rules.PACE_SLOW)), "a fresh session is not clear")


func _check_policies() -> void:
    for seed_value in [1, 2, 3, TEST_SEED]:
        var noted_slow: Dictionary = _play(seed_value, Rules.PACE_SLOW, "note")
        expect(Rules.is_clear(noted_slow) and int(noted_slow["clutter"]) == 0,
            "note-all clears Slow seed %d with no clutter" % seed_value)
    var noted_normal: Dictionary = _play(TEST_SEED, Rules.PACE_NORMAL, "note")
    expect(Rules.is_clear(noted_normal) and int(noted_normal["dissolved"]) == Rules.WAVE_SIZE,
        "note-all clears Normal and dissolves every thought")

    var struck: Dictionary = _play(TEST_SEED, Rules.PACE_SLOW, "strike")
    expect(Rules.is_over(struck) and not Rules.is_clear(struck),
        "strike-all fails: cravings and neutral thoughts pile up in the centre")

    var grasped: Dictionary = _play(TEST_SEED, Rules.PACE_SLOW, "grasp")
    expect(int(grasped["clutter"]) > int(_play(TEST_SEED, Rules.PACE_SLOW, "note")["clutter"]),
        "grasp-all ends with more clutter than note-all")
    expect(int(grasped["created"]) > Rules.WAVE_SIZE, "grasping and striking multiply thoughts")

    var idle: Dictionary = _play(TEST_SEED, Rules.PACE_SLOW, "none")
    expect(Rules.is_over(idle), "doing nothing fills the centre")


func _check_determinism() -> void:
    var first: Dictionary = _play(TEST_SEED, Rules.PACE_SLOW, "grasp")
    var second: Dictionary = _play(TEST_SEED, Rules.PACE_SLOW, "grasp")
    expect(_snapshot(first) == _snapshot(second), "same seed and policy give identical sessions")
    var labels_a: Array = []
    var labels_b: Array = []
    var labels_other: Array = []
    for entry in (Rules.new_session(TEST_SEED, Rules.PACE_SLOW)["schedule"] as Array):
        labels_a.append(entry["label"])
    for entry in (Rules.new_session(TEST_SEED, Rules.PACE_NORMAL)["schedule"] as Array):
        labels_b.append(entry["label"])
    for entry in (Rules.new_session(TEST_SEED + 1, Rules.PACE_SLOW)["schedule"] as Array):
        labels_other.append(entry["label"])
    expect(labels_a == labels_b, "same seed brings the same thoughts at either pace")
    expect(labels_a != labels_other, "a different seed brings a different wave")
