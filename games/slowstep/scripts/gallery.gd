extends RefCounted
## Gallery for Slowstep: finished walks are kept as seed, pace, target and event
## log. A painting is redrawn by replaying its events through the rules, so no
## image is ever stored. Pure data helpers; the save file is handled by progress.gd.

const Rules = preload("res://scripts/slowstep_rules.gd")

const LIMIT: int = 60


static func blank_record(n: int, pace: String, length: String) -> Dictionary:
    return {
        "n": n,
        "seed": Rules.seed_for_walk(n),
        "pace": pace,
        "target": Rules.target_for(length),
        "events": [],
    }


static func record_of(state: Dictionary, n: int) -> Dictionary:
    return {
        "n": n,
        "seed": int(state["seed"]),
        "pace": str(state["pace"]),
        "target": int(state["target"]),
        "events": (state["events"] as Array).duplicate(true),
    }


## Rebuilds the walk from its record. Returns {} when the record is impossible.
static func replay(record: Dictionary) -> Dictionary:
    return Rules.replay(int(record["seed"]), str(record["pace"]), int(record["target"]), record["events"])


static func summary(record: Dictionary) -> Dictionary:
    var state: Dictionary = replay(record)
    if state.is_empty():
        return {"clean": 0, "smudges": 0, "steps": 0, "target": 0}
    return {
        "clean": Rules.clean_count(state),
        "smudges": Rules.smudge_count(state),
        "steps": int(state["steps"]),
        "target": int(state["target"]),
    }


## Saves a finished walk once (idempotent by walk number), keeps the newest LIMIT
## walks and counts heavy walks for the hint.
static func finish(data: Dictionary, state: Dictionary) -> Dictionary:
    var out: Dictionary = data.duplicate(true)
    if not Rules.is_done(state):
        return out
    var n: int = int(out["walk_number"])
    var walks: Array = out["walks"]
    for record in walks:
        if int(record["n"]) == n:
            return out
    walks.append(record_of(state, n))
    while walks.size() > LIMIT:
        walks.pop_front()
    if Rules.is_heavy(state):
        out["heavy_walks"] = int(out["heavy_walks"]) + 1
    return out


static func find(data: Dictionary, n: int) -> Dictionary:
    for record in data["walks"]:
        if int(record["n"]) == n:
            return record
    return {}


static func remove(data: Dictionary, n: int) -> Dictionary:
    var out: Dictionary = data.duplicate(true)
    var kept: Array = []
    for record in out["walks"]:
        if int(record["n"]) != n:
            kept.append(record)
    out["walks"] = kept
    return out
