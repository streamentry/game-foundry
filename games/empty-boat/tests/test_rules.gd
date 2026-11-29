extends SceneTree
## Rules checks for Empty Boat: letting go needs stillness, cooldowns hold, shedding
## beats clinging on the test seeds, determinism, hitbox and knockback scaling, and
## refused input leaves state untouched.

const River = preload("res://scripts/river_rules.gd")
const SEED: int = 4007
const SEEDS: Array = [4007, 4011, 4019, 4031]
const DT: float = 1.0 / 60.0
const MAX_FRAMES: int = 60 * 300
const CALM_FRAMES: int = 600
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


## Reactive lane picker: stay put unless a boat is near, then pick the side with less danger.
func _autopilot(state: Dictionary) -> int:
    var here: int = _danger(state, float(state["x"]))
    if here == 0:
        return 0
    var best: int = here
    var steer: int = 0
    var left: int = _danger(state, float(state["x"]) - 6.0)
    if left < best:
        best = left
        steer = -1
    var right: int = _danger(state, float(state["x"]) + 6.0)
    if right < best:
        steer = 1
    return steer


func _danger(state: Dictionary, x: float) -> int:
    var radius: float = River.hitbox_radius(state)
    var count: int = 0
    for boat in state["boats"]:
        var by: float = float(boat["y"]) - float(state["dist"])
        if by < -radius - 4.0 or by > 30.0:
            continue
        var bx: float = River.ai_x(boat, float(state["elapsed"]))
        if absf(bx - x) < radius + float(boat["r"]) + 3.0:
            count += 1
    return count


## Drifts with no steering until the boat is calm enough to let go.
func _calm(state: Dictionary) -> Dictionary:
    var s: Dictionary = state
    for i in range(CALM_FRAMES):
        if River.can_let_go(s):
            return s
        s = River.step(s, DT, 0)["state"]
    return s


## Waits for calm, then drops the item. Asserts the drop was accepted.
func _drop_calm(state: Dictionary, item: String) -> Dictionary:
    var calm: Dictionary = _calm(state)
    var result: Dictionary = River.shed(calm, item)
    expect(result["ok"], "calm boat can drop %s" % item)
    return result["state"]


## Steps forward with steer=0 for the given number of frames.
func _drift(state: Dictionary, frames: int) -> Dictionary:
    var s: Dictionary = state
    for i in range(frames):
        s = River.step(s, DT, 0)["state"]
    return s


## Tries every carried item in authored order and drops the first one allowed.
func _first_allowed_drop(state: Dictionary) -> Dictionary:
    for item in River.ITEMS:
        if (state["cargo"] as Array).has(item):
            var attempt: Dictionary = River.shed(state, item)
            if attempt["ok"]:
                return attempt
    return {"ok": false, "reason": "none", "state": state}


## Policies over one full run on normal pace.
##   keep:     autopilot steering, never lets go.
##   steady:   autopilot steering, but never leaves the controls alone for a frame.
##   drifter:  autopilot steering, lets go of the first item whenever allowed.
##   burst:    tries to drop all five items at the start, then keeps the autopilot.
func _run(seed_value: int, policy: String) -> Dictionary:
    var state: Dictionary = River.new_river(seed_value, "normal")
    var drops: int = 0
    var flip: int = 1
    var frames: int = 0
    if policy == "burst":
        for item in River.ITEMS:
            var attempt: Dictionary = River.shed(state, item)
            if attempt["ok"]:
                state = attempt["state"]
                drops += 1
    while not River.is_over(state) and frames < MAX_FRAMES:
        var steer: int = _autopilot(state)
        if policy == "steady" and steer == 0:
            flip = -flip
            steer = flip
        if policy == "drifter":
            var dropped: Dictionary = _first_allowed_drop(state)
            if dropped["ok"]:
                state = dropped["state"]
                drops += 1
        state = River.step(state, DT, steer)["state"]
        frames += 1
    return {"state": state, "drops": drops}


func _same_result(a: Dictionary, b: Dictionary) -> bool:
    return a["dist"] == b["dist"] and a["fluster"] == b["fluster"] and a["hits"] == b["hits"] and a["status"] == b["status"]


## Places one AI boat directly on the player so a bump happens on the next step.
func _with_boat_on_player(state: Dictionary) -> Dictionary:
    var boats: Array = []
    var boat: Dictionary = {"y": float(state["dist"]) + 0.5, "cx": float(state["x"]), "amp": 0.0,
        "freq": 0.0, "phase": 0.0, "r": 2.0, "hit": false}
    boats.append(boat)
    var next: Dictionary = state.duplicate(true)
    next["boats"] = boats
    return next


func _initialize() -> void:
    var fresh: Dictionary = River.new_river(SEED, "normal")
    expect(fresh["boats"].size() == River.BOAT_COUNT, "river has the authored boat count")
    expect(River.new_river(SEED, "normal") == fresh, "same seed gives the same river")
    expect(River.new_river(SEED + 1, "normal")["boats"] != fresh["boats"], "different seed gives different boats")
    expect(River.new_river(SEED, "warp")["pace"] == "normal", "unknown pace falls back to normal")
    expect(River.new_river(SEED, "slow")["pace"] == "slow", "slow pace is kept")

    # Stillness gate: fresh boat cannot let go at t=0.
    expect(not River.can_let_go(fresh), "a fresh boat cannot let go at t=0")
    for item in River.ITEMS:
        var at_start: Dictionary = River.shed(fresh, item)
        expect(not at_start["ok"], "dropping %s at t=0 is refused" % item)
        expect(at_start["state"] == fresh, "refused drop of %s at t=0 leaves state unchanged" % item)
    expect(River.shed(fresh, "title")["reason"] == "still steering", "t=0 drop reason is still steering")
    expect(River.letting_go_hint(fresh).begins_with("Steering."), "t=0 hint explains the drift wait")

    # Hitbox and mass scaling.
    expect(is_equal_approx(River.hitbox_radius(fresh), 11.5), "full cargo hitbox is 11.5")
    var empty: Dictionary = fresh
    for item in River.ITEMS:
        empty = _drop_calm(empty, item)
    expect(is_equal_approx(River.hitbox_radius(empty), River.HULL_RADIUS), "empty boat has the tiny hull radius")
    expect(is_equal_approx(River.total_mass(empty), River.HULL_MASS), "empty boat has hull mass only")

    var walker: Dictionary = fresh
    var last_radius: float = River.hitbox_radius(walker)
    var last_mass: float = River.total_mass(walker)
    for item in River.ITEMS:
        walker = _drop_calm(walker, item)
        var radius: float = River.hitbox_radius(walker)
        var mass: float = River.total_mass(walker)
        expect(radius < last_radius, "shedding %s strictly shrinks the hitbox" % item)
        expect(mass < last_mass, "shedding %s strictly lowers mass" % item)
        last_radius = radius
        last_mass = mass

    # Shedding rules: only carried items, permanent, never mutates on failure.
    var calm: Dictionary = _calm(fresh)
    var once: Dictionary = River.shed(calm, "title")
    expect(once["ok"], "carried title can be shed once calm")
    var dropped: Dictionary = once["state"]
    expect(not (dropped["cargo"] as Array).has("title"), "shed title leaves cargo")
    expect((dropped["shed"] as Array).has("title"), "shed title is recorded")
    expect(not River.shed(dropped, "title")["ok"], "shedding the same item twice fails")
    expect(River.shed(dropped, "title")["reason"] == "not carried", "repeat drop reports not carried")
    var repeat: Dictionary = River.shed(dropped, "title")
    expect(repeat["state"] == dropped, "failed repeat shed does not mutate")
    expect(not River.shed(calm, "dragon")["ok"], "unknown item fails")
    var nothing: Dictionary = River.shed(calm, "dragon")
    expect(nothing["state"] == calm, "unknown item shed leaves state unchanged")
    var stepped: Dictionary = River.step(dropped, DT, 0)["state"]
    expect(not (stepped["cargo"] as Array).has("title"), "shedding is permanent across steps")

    # Steering blocks letting go: a steer frame resets the drift window.
    var steering: Dictionary = River.step(calm, DT, 1)["state"]
    var steer_try: Dictionary = River.shed(steering, "trophy")
    expect(not steer_try["ok"], "drop rejected while steering")
    expect(steer_try["reason"] == "still steering", "steering rejection says still steering")
    expect(steer_try["state"] == steering, "steering rejection leaves state unchanged")
    expect(not River.can_let_go(steering), "steering boat is not calm")
    expect(River.letting_go_hint(steering).begins_with("Steering."), "steering hint names the controls")
    var before_drift: Dictionary = _drift(steering, 60)
    expect(River.shed(before_drift, "trophy")["reason"] == "still steering", "a drift shorter than the window is still refused")
    expect(River.can_let_go(_drift(steering, 100)), "a drift longer than the window allows letting go")

    # Fluster gate: at or below the threshold is calm; above it refuses.
    var fluttered: Dictionary = _calm(fresh)
    fluttered["fluster"] = River.CALM_FLUSTER + 0.5
    var flustered_try: Dictionary = River.shed(fluttered, "armour")
    expect(not flustered_try["ok"] and flustered_try["reason"] == "too flustered", "drop refused above the fluster threshold")
    expect(flustered_try["state"] == fluttered, "fluster refusal leaves state unchanged")
    expect(River.letting_go_hint(fluttered).begins_with("Too flustered"), "fluster hint says too flustered")
    var at_threshold: Dictionary = _calm(fresh)
    at_threshold["fluster"] = River.CALM_FLUSTER
    expect(River.shed(at_threshold, "armour")["ok"], "fluster exactly at the threshold allows a drop")

    # Cooldown: one drop, then a wait, then the next drop.
    var first_drop: Dictionary = River.shed(_calm(fresh), "title")
    var cooling: Dictionary = first_drop["state"]
    var too_soon: Dictionary = River.shed(cooling, "trophy")
    expect(not too_soon["ok"] and too_soon["reason"] == "wait", "a second drop right after the first waits")
    expect(too_soon["state"] == cooling, "cooldown refusal leaves state unchanged")
    expect(River.letting_go_hint(cooling).begins_with("Wait"), "cooldown hint says wait")
    var part_cooldown: Dictionary = _drift(cooling, 150)
    expect(River.shed(part_cooldown, "trophy")["reason"] == "wait", "cooldown holds for most of its length")
    var cooled: Dictionary = _drift(cooling, 200)
    expect(River.shed(cooled, "trophy")["ok"], "cooldown ends and the next drop is allowed")

    # Invalid input: ok=false and the same state comes back.
    for bad_dt in [0.0, -1.0, NAN, INF, 0.6]:
        var rejected: Dictionary = River.step(fresh, bad_dt, 0)
        expect(not rejected["ok"] and rejected["state"] == fresh, "step rejects dt %s" % str(bad_dt))
    for bad_steer in [2, -2]:
        var rejected_steer: Dictionary = River.step(fresh, DT, bad_steer)
        expect(not rejected_steer["ok"] and rejected_steer["state"] == fresh, "step rejects steer %d" % bad_steer)
    var won_state: Dictionary = fresh.duplicate(true)
    won_state["status"] = "won"
    expect(not River.step(won_state, DT, 0)["ok"], "finished run refuses further steps")
    expect(not River.shed(won_state, "title")["ok"], "finished run refuses shedding")
    expect(River.shed(won_state, "title")["reason"] == "run over", "finished run says run over")

    # Pace: slow is never harder to let go than normal.
    expect(River.DRIFT_WINDOW["slow"] <= River.DRIFT_WINDOW["normal"], "slow drift window is no longer than normal")
    expect(River.DROP_COOLDOWN["slow"] <= River.DROP_COOLDOWN["normal"], "slow cooldown is no longer than normal")

    # Steering: gentle lateral motion that respects the banks.
    var start: Dictionary = fresh
    var right: Dictionary = start
    for i in range(30):
        right = River.step(right, DT, 1)["state"]
    expect(float(right["x"]) > float(start["x"]), "steer right moves the boat right")
    var left: Dictionary = start
    for i in range(30):
        left = River.step(left, DT, -1)["state"]
    expect(float(left["x"]) < float(start["x"]), "steer left moves the boat left")
    var edge: Dictionary = start
    for i in range(600):
        edge = River.step(edge, DT, 1)["state"]
    expect(float(edge["x"]) <= River.RIVER_WIDTH - River.hitbox_radius(edge) + 0.001, "boat stays inside the right bank")

    # Progress and pace.
    var slow_state: Dictionary = River.new_river(SEED, "slow")
    var normal_state: Dictionary = River.new_river(SEED, "normal")
    for i in range(60):
        slow_state = River.step(slow_state, DT, 0)["state"]
        normal_state = River.step(normal_state, DT, 0)["state"]
    expect(float(normal_state["dist"]) > float(slow_state["dist"]), "normal pace scrolls faster than slow")
    expect(is_equal_approx(float(normal_state["dist"]), River.SCROLL_SPEED["normal"] * 1.0), "normal covers 20 units per second")

    var near_end: Dictionary = River.new_river(SEED, "normal")
    near_end["dist"] = River.LENGTH - 0.05
    near_end["boats"] = []
    var finished: Dictionary = River.step(near_end, DT, 0)["state"]
    expect(River.is_won(finished) and River.is_over(finished), "reaching the mouth wins")
    expect(float(finished["dist"]) == River.LENGTH, "distance clamps at the mouth")

    # Collisions: once per boat, heavier cargo knocks harder.
    var heavy_hit: Dictionary = River.step(_with_boat_on_player(fresh), DT, 0)["state"]
    expect(heavy_hit["hits"] == 1, "a boat on the player registers one hit")
    var light_hit: Dictionary = River.step(_with_boat_on_player(empty.duplicate(true)), DT, 0)["state"]
    expect(int(light_hit["hits"]) == int(empty["hits"]) + 1, "an empty boat still registers the bump")
    expect(float(heavy_hit["fluster"]) > float(light_hit["fluster"]), "heavy cargo raises more fluster than empty")
    expect(float(heavy_hit["lock"]) > float(light_hit["lock"]), "heavy cargo loses steering for longer")
    expect(float(heavy_hit["lock"]) > 0.0 and float(light_hit["lock"]) > 0.0, "every bump briefly locks steering")
    var stuck: Dictionary = heavy_hit
    for i in range(30):
        stuck = River.step(stuck, DT, 0)["state"]
    expect(stuck["hits"] == 1, "a boat that stays overlapped counts once")

    var bumped_base: Dictionary = River.step(_with_boat_on_player(fresh), DT, 0)["state"]
    var locked_right: Dictionary = River.step(bumped_base, DT, 1)["state"]
    var locked_left: Dictionary = River.step(bumped_base, DT, -1)["state"]
    expect(is_equal_approx(float(locked_right["vx"]), float(locked_left["vx"])), "steering input is ignored while locked")
    var unlocked_right: Dictionary = River.step(fresh, DT, 1)["state"]
    expect(float(unlocked_right["vx"]) > 0.0, "unlocked steering responds to input")

    var overflowing: Dictionary = _with_boat_on_player(fresh)
    overflowing["fluster"] = River.FLUSTER_MAX - 0.5
    var burst: Dictionary = River.step(overflowing, DT, 0)["state"]
    expect(River.is_over(burst) and not River.is_won(burst), "fluster maxing out loses the run")
    expect(float(burst["fluster"]) == River.FLUSTER_MAX, "fluster caps at its maximum")

    var bounded_ok: bool = true
    for t in range(0, 200):
        var x: float = River.ai_x(fresh["boats"][0], float(t) * 0.5)
        if x < 0.0 or x > River.RIVER_WIDTH:
            bounded_ok = false
    expect(bounded_ok, "AI boats stay inside the river banks")

    var captain_full: String = River.captain_line(fresh)
    var captain_empty: String = River.captain_line(empty)
    expect(captain_full != captain_empty, "captain grumbles differently when heavy and empty")

    # Policies on the same seeds: clinging loses, constant steering never lets go, drifting wins.
    for seed_value in SEEDS:
        var keep: Dictionary = _run(seed_value, "keep")["state"]
        var steady: Dictionary = _run(seed_value, "steady")
        var drifter: Dictionary = _run(seed_value, "drifter")
        var drifted: Dictionary = drifter["state"]
        expect(River.is_over(keep) and not River.is_won(keep), "keep-everything loses on seed %d" % seed_value)
        expect(int(steady["drops"]) == 0, "constant steering never gets calm enough to drop on seed %d" % seed_value)
        expect(not River.is_won(steady["state"]), "constant steering does not reach the mouth on seed %d" % seed_value)
        expect(River.is_won(drifted), "drifting and letting go one item at a time wins on seed %d" % seed_value)
        expect(int(drifter["drops"]) == River.ITEMS.size(), "drifter lets go of all five items on seed %d" % seed_value)
        expect(int(keep["hits"]) > int(drifted["hits"]), "keeping cargo collides more often than drifting on seed %d" % seed_value)

        var burst_run: Dictionary = _run(seed_value, "burst")
        expect(int(burst_run["drops"]) <= 1, "dropping everything at t=0 drops at most one item on seed %d" % seed_value)

    # Determinism of the full runs.
    var keep_once: Dictionary = _run(SEED, "keep")["state"]
    var keep_again: Dictionary = _run(SEED, "keep")["state"]
    expect(_same_result(keep_once, keep_again), "same seed and keep policy replay identically")
    var drift_once: Dictionary = _run(SEED, "drifter")["state"]
    var drift_again: Dictionary = _run(SEED, "drifter")["state"]
    expect(drift_once == drift_again, "same seed and drifter policy replay identically, state for state")

    print("Empty Boat rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
