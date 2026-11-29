extends RefCounted
## Pure rules for Empty Boat. No Node, Input, scene or OS-time access.
## Time moves only through step(). Every other function is a pure function of its inputs.
## Cargo adds hitbox radius and mass; shedding is the only way to get smaller.
## Letting go needs stillness: calm fluster, a drift window without steering, and a
## cooldown between drops. Refused drops say why and leave the state untouched.

const RIVER_WIDTH: float = 100.0
const LENGTH: float = 1200.0
const BOAT_COUNT: int = 40
const HULL_RADIUS: float = 1.0
const HULL_MASS: float = 1.0
const STEER_SPEED: float = 18.0
const SCROLL_SPEED: Dictionary = {"slow": 14.0, "normal": 20.0}
const IMPULSE_PER_MASS: float = 0.08
const HIT_FLUSTER: float = 3.0
const FLUSTER_PER_MASS: float = 2.6
const FLUSTER_DECAY: float = 5.0
const FLUSTER_MAX: float = 100.0
const CALM_FLUSTER: float = 20.0
const DRIFT_WINDOW: Dictionary = {"slow": 1.2, "normal": 1.5}
const DROP_COOLDOWN: Dictionary = {"slow": 2.5, "normal": 3.0}
const LOCK_PER_MASS: float = 0.1
const LOCK_MAX: float = 2.0
const BUMP_FLASH: float = 1.0
const MAX_DT: float = 0.5
const ITEMS: Array = ["title", "trophy", "armour", "grudge", "reputation"]
const ITEM_DATA: Dictionary = {
    "title": {"label": "Title", "mass": 3.0, "radius": 2.0},
    "trophy": {"label": "Trophy", "mass": 2.0, "radius": 2.0},
    "armour": {"label": "Armour", "mass": 4.0, "radius": 3.0},
    "grudge": {"label": "Grudge", "mass": 2.0, "radius": 1.5},
    "reputation": {"label": "Reputation", "mass": 3.0, "radius": 2.0},
}


## Builds a deterministic river: the same seed and pace always give the same boats.
static func new_river(seed_value: int, pace: String) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var spacing: float = (LENGTH - 180.0) / float(BOAT_COUNT)
    var boats: Array = []
    for i in range(BOAT_COUNT):
        var jitter: float = rng.randf_range(-0.35, 0.35) * spacing
        boats.append({
            "y": 150.0 + spacing * float(i) + jitter,
            "cx": rng.randf_range(20.0, 80.0),
            "amp": rng.randf_range(8.0, 22.0),
            "freq": rng.randf_range(0.5, 1.2),
            "phase": rng.randf_range(0.0, TAU),
            "r": rng.randf_range(2.0, 3.5),
            "hit": false,
        })
    var mode: String = pace if SCROLL_SPEED.has(pace) else "normal"
    return {
        "seed": seed_value,
        "pace": mode,
        "status": "running",
        "dist": 0.0,
        "elapsed": 0.0,
        "x": RIVER_WIDTH * 0.5,
        "vx": 0.0,
        "lock": 0.0,
        "fluster": 0.0,
        "bumped": 0.0,
        "quiet": 0.0,
        "cooldown": 0.0,
        "hits": 0,
        "cargo": ITEMS.duplicate(),
        "shed": [],
        "boats": boats,
    }


## Lateral position of an AI boat at a given elapsed time, kept inside the banks.
static func ai_x(boat: Dictionary, elapsed: float) -> float:
    var raw: float = float(boat["cx"]) + float(boat["amp"]) * sin(float(boat["freq"]) * elapsed + float(boat["phase"]))
    var edge: float = float(boat["r"])
    return clampf(raw, edge, RIVER_WIDTH - edge)


static func carried_count(state: Dictionary) -> int:
    return (state["cargo"] as Array).size()


static func total_mass(state: Dictionary) -> float:
    var mass: float = HULL_MASS
    for item in state["cargo"]:
        mass += float(ITEM_DATA[item]["mass"])
    return mass


static func hitbox_radius(state: Dictionary) -> float:
    var radius: float = HULL_RADIUS
    for item in state["cargo"]:
        radius += float(ITEM_DATA[item]["radius"])
    return radius


## Seconds the player must leave the controls alone before a drop is allowed.
static func drift_window(state: Dictionary) -> float:
    return float(DRIFT_WINDOW[state["pace"]])


## Seconds between one drop and the next allowed drop.
static func drop_cooldown(state: Dictionary) -> float:
    return float(DROP_COOLDOWN[state["pace"]])


## Why the boat is not calm enough to let go right now, or "" when it is.
static func stillness_block(state: Dictionary) -> String:
    if is_over(state):
        return "run over"
    if float(state["cooldown"]) > 0.0:
        return "wait"
    if float(state["quiet"]) < drift_window(state):
        return "still steering"
    if float(state["fluster"]) > CALM_FLUSTER:
        return "too flustered"
    return ""


## Why one carried item cannot be dropped right now, or "" when it can.
static func drop_block_reason(state: Dictionary, item: String) -> String:
    if not (state["cargo"] as Array).has(item):
        return "not carried"
    return stillness_block(state)


static func can_let_go(state: Dictionary) -> bool:
    return carried_count(state) > 0 and stillness_block(state) == ""


## One line for the player explaining when letting go is possible.
static func letting_go_hint(state: Dictionary) -> String:
    if carried_count(state) == 0:
        return "Nothing left to let go."
    match stillness_block(state):
        "run over":
            return "The run is over."
        "wait":
            return "Wait %.1f s before letting go again." % float(state["cooldown"])
        "still steering":
            return "Steering. Release the controls for %.1f s more." % (drift_window(state) - float(state["quiet"]))
        "too flustered":
            return "Too flustered to let go. Fluster must fall to %d or less." % int(CALM_FLUSTER)
    return "Calm — you can let go."


## Drops one carried item for the rest of the run. Refused drops return ok=false,
## a reason, and the same state object.
static func shed(state: Dictionary, item: String) -> Dictionary:
    var reason: String = drop_block_reason(state, item)
    if reason != "":
        return {"ok": false, "reason": reason, "state": state}
    var next: Dictionary = state.duplicate(true)
    var cargo: Array = next["cargo"]
    cargo.erase(item)
    var shed_items: Array = next["shed"]
    shed_items.append(item)
    next["cooldown"] = drop_cooldown(state)
    return {"ok": true, "reason": "", "state": next}


## Advances the run by dt seconds. steer is -1 (left), 0 or 1 (right).
## Invalid dt, steer or a finished run returns ok=false and the original state.
static func step(state: Dictionary, dt: float, steer: int) -> Dictionary:
    if not _valid_step(state, dt, steer):
        return {"ok": false, "state": state}
    var next: Dictionary = state.duplicate(true)
    var locked: bool = float(state["lock"]) > 0.0
    _advance_river(next, dt)
    _track_stillness(next, dt, steer)
    _steer_boat(next, dt, steer, locked)
    _collide(next)
    _settle(next)
    return {"ok": true, "state": next}


static func is_over(state: Dictionary) -> bool:
    return state["status"] != "running"


static func is_won(state: Dictionary) -> bool:
    return state["status"] == "won"


static func progress_ratio(state: Dictionary) -> float:
    return clampf(float(state["dist"]) / LENGTH, 0.0, 1.0)


static func fluster_ratio(state: Dictionary) -> float:
    return clampf(float(state["fluster"]) / FLUSTER_MAX, 0.0, 1.0)


## One short line from the captain, chosen from cargo and the latest bump.
static func captain_line(state: Dictionary) -> String:
    if is_won(state):
        return "Captain: 'Ashore. Nobody needs to hear about the bump.'"
    if is_over(state):
        return "Captain: 'Enough. Everyone off the boat.'"
    var count: int = carried_count(state)
    var bumped: bool = float(state["bumped"]) > 0.0
    if bumped and count >= 4:
        return "Captain: 'Careful! The title is delicate!'"
    if bumped and count >= 1:
        return "Captain: 'Ouch. That one was my reputation.'"
    if bumped:
        return "Captain: *shrugs* 'Bump. Still floating.'"
    if count >= 4:
        return "Captain: 'Heavy as ever. Mind the trophy.'"
    if count >= 1:
        return "Captain: 'Light enough. Keep steady.'"
    return "Captain: 'Nothing left to carry. Lovely.'"


static func _valid_step(state: Dictionary, dt: float, steer: int) -> bool:
    if state["status"] != "running":
        return false
    if not is_finite(dt) or dt <= 0.0 or dt > MAX_DT:
        return false
    return [-1, 0, 1].has(steer)


static func _advance_river(state: Dictionary, dt: float) -> void:
    var speed: float = float(SCROLL_SPEED[state["pace"]])
    state["elapsed"] = float(state["elapsed"]) + dt
    state["dist"] = float(state["dist"]) + speed * dt
    state["lock"] = maxf(0.0, float(state["lock"]) - dt)
    state["bumped"] = maxf(0.0, float(state["bumped"]) - dt)
    state["cooldown"] = maxf(0.0, float(state["cooldown"]) - dt)
    state["fluster"] = maxf(0.0, float(state["fluster"]) - FLUSTER_DECAY * dt)


## Any steer input restarts the drift window; a quiet frame adds to it.
static func _track_stillness(state: Dictionary, dt: float, steer: int) -> void:
    state["quiet"] = 0.0 if steer != 0 else float(state["quiet"]) + dt


static func _steer_boat(state: Dictionary, dt: float, steer: int, locked: bool) -> void:
    var target: float = 0.0 if locked else float(steer) * STEER_SPEED
    var rate: float = 2.0 if locked else 8.0
    var vx: float = lerpf(float(state["vx"]), target, minf(1.0, rate * dt))
    var radius: float = hitbox_radius(state)
    var x: float = float(state["x"]) + vx * dt
    if x <= radius or x >= RIVER_WIDTH - radius:
        x = clampf(x, radius, RIVER_WIDTH - radius)
        vx = 0.0
    state["vx"] = vx
    state["x"] = x


## Each AI boat can bump the player once per pass. Heavier cargo bumps harder.
static func _collide(state: Dictionary) -> void:
    var mass: float = total_mass(state)
    var radius: float = hitbox_radius(state)
    var x: float = float(state["x"])
    var boats: Array = state["boats"]
    for boat in boats:
        if boat["hit"]:
            continue
        var by: float = float(boat["y"]) - float(state["dist"])
        var bx: float = ai_x(boat, float(state["elapsed"]))
        if Vector2(bx - x, by).length() < radius + float(boat["r"]):
            boat["hit"] = true
            _bump(state, 1.0 if x >= bx else -1.0, mass)


static func _bump(state: Dictionary, direction: float, mass: float) -> void:
    state["vx"] = float(state["vx"]) + direction * IMPULSE_PER_MASS * mass
    state["fluster"] = float(state["fluster"]) + HIT_FLUSTER + FLUSTER_PER_MASS * mass
    state["lock"] = minf(LOCK_MAX, maxf(float(state["lock"]), LOCK_PER_MASS * mass))
    state["bumped"] = BUMP_FLASH
    state["hits"] = int(state["hits"]) + 1


static func _settle(state: Dictionary) -> void:
    if float(state["fluster"]) >= FLUSTER_MAX:
        state["fluster"] = FLUSTER_MAX
        state["status"] = "lost"
    elif float(state["dist"]) >= LENGTH:
        state["dist"] = LENGTH
        state["status"] = "won"
