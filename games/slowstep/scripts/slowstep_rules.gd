extends RefCounted
## Slowstep rules: a walking-meditation cadence game, pure logic only.
## No Node, Input, OS or clock access. Time enters only as the t argument of
## add_step, app_switched and tick, so a real step sensor can feed the same
## calls later. Refused calls return the caller's state unchanged.

const Painting = preload("res://scripts/painting.gd")

const VERSION: int = 2
const DEFAULT_TARGET: int = 40
const MIN_TARGET: int = 1
const MAX_TARGET: int = 200
const PROMPT_EVERY: int = 5
const PROMPT_SECONDS: float = 6.0
const ERRATIC_TOLERANCE: float = 0.4
const PACES: Array = ["normal", "slow"]
## Slow accepts everything Normal accepts and also longer pauses, so it is never
## stricter than Normal for any interval sequence (tests/test_walks.gd checks this).
const BANDS: Dictionary = {
    "normal": {"low": 1.2, "high": 2.5},
    "slow": {"low": 1.2, "high": 3.6},
}
const LENGTHS: Dictionary = {"short": 20, "medium": 40, "long": 80}
const LENGTH_ORDER: Array = ["short", "medium", "long"]
const DEFAULT_LENGTH: String = "medium"
const WALK_SEED_STRIDE: int = 7919
## A finished walk is heavy when smudges * HEAVY_DIVISOR >= steps (one step in four).
const HEAVY_DIVISOR: int = 4
const HINT_QUESTION_AFTER: int = 2
const HINT_PLAIN_AFTER: int = 4
const PROMPTS: Array = [
    "Notice something blue.",
    "Feel your heel touch down.",
    "Hear the farthest sound.",
    "Let your shoulders drop an inch.",
    "Notice the air on your skin.",
    "Look ahead, not down.",
    "Feel the ground take your weight.",
    "Count nothing. Just walk.",
    "Notice one thing that is moving nearby.",
    "Let your breath follow your steps.",
]


static func new_walk(seed_value: int, pace: String, target: int = DEFAULT_TARGET) -> Dictionary:
    var chosen_pace: String = pace if PACES.has(pace) else "normal"
    return {
        "version": VERSION,
        "seed": posmod(seed_value, Painting.SEED_RANGE),
        "pace": chosen_pace,
        "target": clampi(target, MIN_TARGET, MAX_TARGET),
        "steps": 0,
        "last_step_t": -1.0,
        "last_event_t": -1.0,
        "prev_interval": -1.0,
        "clean_run": 0,
        "prompts_shown": 0,
        "prompt": {},
        "strokes": [],
        "smudges": [],
        "events": [],
    }


static func target_for(length: String) -> int:
    return int(LENGTHS.get(length, LENGTHS[DEFAULT_LENGTH]))


static func length_for_target(target: int) -> String:
    for key in LENGTH_ORDER:
        if int(LENGTHS[key]) == target:
            return key
    return DEFAULT_LENGTH


## Each walk number gets its own seed, so every walk paints a different landscape.
static func seed_for_walk(walk_number: int) -> int:
    return posmod(walk_number * WALK_SEED_STRIDE + 13, Painting.SEED_RANGE)


static func is_valid_time(state: Dictionary, t: float) -> bool:
    return is_finite(t) and t >= 0.0 and t > float(state["last_event_t"])


static func is_done(state: Dictionary) -> bool:
    return int(state["steps"]) >= int(state["target"])


static func progress(state: Dictionary) -> float:
    return clampf(float(state["steps"]) / float(state["target"]), 0.0, 1.0)


## A finished walk counts as heavy when smudges cover about a quarter of its steps.
static func is_heavy(state: Dictionary) -> bool:
    return smudge_count(state) * HEAVY_DIVISOR >= int(state["target"])


## 0 = no hint, 1 = a question, 2 = a plainer sentence. Hints only follow repeated heavy walks.
static func hint_stage(heavy_walks: int) -> int:
    if heavy_walks >= HINT_PLAIN_AFTER:
        return 2
    if heavy_walks >= HINT_QUESTION_AFTER:
        return 1
    return 0


static func outcome_rank(outcome: String) -> int:
    match outcome:
        "clean":
            return 0
        "loose":
            return 1
    return 2


## Scores one interval. interval < 0 means there is no previous step to judge.
static func classify(pace: String, interval: float, previous: float) -> String:
    if interval < 0.0:
        return "clean"
    var band: Dictionary = BANDS.get(pace, BANDS["normal"])
    if interval < float(band["low"]):
        return "smudge"
    if previous >= 0.0 and absf(interval - previous) > ERRATIC_TOLERANCE:
        return "smudge"
    if interval > float(band["high"]):
        return "loose"
    return "clean"


## Accepts one step at time t (seconds). Returns {ok, clean, outcome, state, reason}.
static func add_step(state: Dictionary, t: float) -> Dictionary:
    if is_done(state) or not is_valid_time(state, t):
        return _refused(state, "walk finished or timestamp not increasing")
    var after: Dictionary = state.duplicate(true)
    _expire(after, t)
    var interval: float = _interval(after, t)
    var outcome: String = classify(str(after["pace"]), interval, float(after["prev_interval"]))
    _paint(after, outcome)
    _advance(after, t, interval, outcome)
    return {"ok": true, "clean": outcome == "clean", "outcome": outcome, "state": after, "reason": ""}


## Leaving the app smudges the painting and restarts the cadence.
static func app_switched(state: Dictionary, t: float) -> Dictionary:
    if is_done(state) or not is_valid_time(state, t):
        return state
    var after: Dictionary = state.duplicate(true)
    _expire(after, t)
    var marks: Array = after["smudges"]
    marks.append(Painting.smudge_at(int(after["seed"]), int(after["steps"]), int(after["target"])))
    var events: Array = after["events"]
    events.append({"k": "a", "t": t})
    after["last_event_t"] = t
    after["last_step_t"] = -1.0
    after["prev_interval"] = -1.0
    after["clean_run"] = 0
    return after


## Advances the clock only: expires a prompt whose time has passed.
static func tick(state: Dictionary, t: float) -> Dictionary:
    var prompt: Dictionary = state["prompt"]
    if prompt.is_empty() or not is_finite(t) or t < float(state["last_event_t"]):
        return state
    var after: Dictionary = state.duplicate(true)
    _expire(after, t)
    return after


static func current_prompt(state: Dictionary) -> String:
    var prompt: Dictionary = state["prompt"]
    return str(prompt.get("text", ""))


static func strokes(state: Dictionary) -> Array:
    var marks: Array = state["strokes"]
    return marks.duplicate(true)


static func smudges(state: Dictionary) -> Array:
    var marks: Array = state["smudges"]
    return marks.duplicate(true)


static func clean_count(state: Dictionary) -> int:
    var count: int = 0
    for stroke in state["strokes"]:
        if stroke["clean"]:
            count += 1
    return count


static func smudge_count(state: Dictionary) -> int:
    var marks: Array = state["smudges"]
    return marks.size()


## Rebuilds a walk from its seed, pace, target and event log. Returns {} if any
## event is impossible, so a tampered save can never produce a walk.
static func replay(seed_value: int, pace: String, target: int, events: Array) -> Dictionary:
    var state: Dictionary = new_walk(seed_value, pace, target)
    for entry in events:
        if typeof(entry) != TYPE_DICTIONARY:
            return {}
        var kind: Variant = entry.get("k", "")
        var t: float = float(entry.get("t", -1.0))
        if kind == "s":
            var result: Dictionary = add_step(state, t)
            if not result["ok"]:
                return {}
            state = result["state"]
        elif kind == "a":
            if is_done(state) or not is_valid_time(state, t):
                return {}
            state = app_switched(state, t)
        else:
            return {}
    return state


static func _refused(state: Dictionary, reason: String) -> Dictionary:
    return {"ok": false, "clean": false, "outcome": "", "state": state, "reason": reason}


static func _interval(state: Dictionary, t: float) -> float:
    var last: float = float(state["last_step_t"])
    if last < 0.0:
        return -1.0
    return t - last


static func _paint(state: Dictionary, outcome: String) -> void:
    var index: int = int(state["steps"])
    var seed_value: int = int(state["seed"])
    var total: int = int(state["target"])
    var spot: Dictionary = Painting.stroke_at(seed_value, index, total)
    spot["index"] = index
    spot["outcome"] = outcome
    spot["clean"] = outcome == "clean"
    var marks: Array = state["strokes"]
    marks.append(spot)
    if outcome == "smudge":
        var smudges_list: Array = state["smudges"]
        smudges_list.append(Painting.smudge_at(seed_value, index, total))


static func _advance(state: Dictionary, t: float, interval: float, outcome: String) -> void:
    state["steps"] = int(state["steps"]) + 1
    state["last_step_t"] = t
    state["last_event_t"] = t
    state["prev_interval"] = interval
    var events: Array = state["events"]
    events.append({"k": "s", "t": t})
    if outcome == "clean":
        state["clean_run"] = int(state["clean_run"]) + 1
    _maybe_prompt(state, t)


## At most one prompt at a time: a new one only appears when none is showing.
static func _maybe_prompt(state: Dictionary, t: float) -> void:
    var prompt: Dictionary = state["prompt"]
    if not prompt.is_empty() or int(state["clean_run"]) < PROMPT_EVERY:
        return
    var shown: int = int(state["prompts_shown"])
    var pick: int = posmod(int(state["seed"]) + shown * 7, PROMPTS.size())
    state["prompt"] = {"text": PROMPTS[pick], "until": t + PROMPT_SECONDS}
    state["prompts_shown"] = shown + 1
    state["clean_run"] = 0


static func _expire(state: Dictionary, t: float) -> void:
    var prompt: Dictionary = state["prompt"]
    if not prompt.is_empty() and t >= float(prompt["until"]):
        state["prompt"] = {}
