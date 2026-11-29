extends RefCounted
## Scripted players for the tests. They act only through the public rules.
## NOTE: name the oldest thought in the ring, at most one press per 1.5 s.
## IMPERFECT: same, but every 6th press names the wrong label (a deliberately imperfect noter).
## GRAB / STRIKE / GRASP: act on gold / red / both, every 0.5 s. IDLE: never acts.

const Catalog = preload("res://scripts/note_catalog.gd")
const Rules = preload("res://scripts/note_rules.gd")

const TICK: float = 0.1
const NOTE_CADENCE: float = 1.5
const REACT_CADENCE: float = 0.5
const MISLABEL_EVERY: int = 6
const STEP_LIMIT: int = 40000

const NOTE: String = "note"
const IMPERFECT: String = "imperfect"
const GRAB: String = "grab"
const STRIKE: String = "strike"
const GRASP: String = "grasp"
const IDLE: String = "idle"
const TWIST_POLICIES: Array = [GRAB, STRIKE, GRASP, IDLE]


static func play(params: Dictionary, pace: int, policy: String) -> Dictionary:
    var state: Dictionary = Rules.new_session(params, pace)
    var cooldown: float = 0.0
    var presses: int = 0
    for i in range(STEP_LIMIT):
        if Rules.is_over(state):
            break
        Rules.step(state, TICK)
        cooldown -= TICK
        if policy == IDLE or cooldown > 0.0:
            continue
        if policy == NOTE or policy == IMPERFECT:
            var ring: Array = Rules.ring_thoughts(state)
            if ring.is_empty():
                continue
            var label: String = String(ring[0]["label"])
            if policy == IMPERFECT and presses % MISLABEL_EVERY == MISLABEL_EVERY - 1:
                label = _other_label(params, label)
            Rules.note(state, label)
            presses += 1
            cooldown = NOTE_CADENCE
        elif _react(state, policy):
            cooldown = REACT_CADENCE
    return state


static func summary(state: Dictionary) -> Dictionary:
    return {
        "clear": Rules.is_clear(state),
        "clutter": int(state["clutter"]),
        "created": int(state["created"]),
        "dissolved": int(state["dissolved"]),
    }


static func _other_label(params: Dictionary, target: String) -> String:
    for label in params["labels"]:
        if String(label) != target:
            return String(label)
    return target


static func _react(state: Dictionary, policy: String) -> bool:
    var thoughts: Array = state["thoughts"]
    for thought in thoughts:
        var group: String = Catalog.group_of(String(thought["label"]))
        var id: int = int(thought["id"])
        if group == Catalog.GROUP_CRAVING and (policy == GRAB or policy == GRASP):
            return bool(Rules.grab(state, id)["ok"])
        if group == Catalog.GROUP_AVERSION and (policy == STRIKE or policy == GRASP):
            return bool(Rules.strike(state, id)["ok"])
    return false
