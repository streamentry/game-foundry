extends RefCounted
## Lifetime "light log": tiers reached, games finished and best score.
## Stored in its own file so the game save (progress.gd) never changes.
## Corrupt or tampered data never crashes: each bad field falls back to its
## empty value. Every function returns NEW dictionaries and never mutates input.

const Palette = preload("res://scripts/palette.gd")

const FILE_PATH: String = "user://twin-frames_records.json"
const VERSION: int = 1
const MAX_COUNT: int = 1000000000
const MAX_KEY_LENGTH: int = 512
const TOP_TIER: int = 8


## A fresh light log: nothing reached, no games finished.
static func empty() -> Dictionary:
    return {
        "version": VERSION,
        "top_tier": 0,
        "reached": _no_tiers(),
        "games_finished": 0,
        "best_score": 0,
        "finished_seen": "",
    }


## Pure validation of already-parsed data. Used by load_records and by tests.
static func validated(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY:
        return empty()
    var data: Dictionary = raw
    if not _whole(data.get("version"), VERSION, VERSION):
        return empty()
    var result: Dictionary = empty()
    if _whole(data.get("top_tier"), 0, TOP_TIER):
        result["top_tier"] = int(data["top_tier"])
    var reached: Variant = _valid_reached(data.get("reached"))
    if reached != null:
        result["reached"] = reached
    if _whole(data.get("games_finished"), 0, MAX_COUNT):
        result["games_finished"] = int(data["games_finished"])
    if _whole(data.get("best_score"), 0, MAX_COUNT):
        result["best_score"] = int(data["best_score"])
    var seen: Variant = data.get("finished_seen")
    if typeof(seen) == TYPE_STRING:
        var text: String = seen
        if text.length() <= MAX_KEY_LENGTH:
            result["finished_seen"] = text
    return result


## Returns the validated log, or empty() when the file is missing or corrupt.
static func load_records() -> Dictionary:
    if not FileAccess.file_exists(FILE_PATH):
        return empty()
    var file := FileAccess.open(FILE_PATH, FileAccess.READ)
    if file == null:
        return empty()
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK:
        return empty()
    return validated(parser.data)


## Writes the validated log atomically: temp file first, then rename.
static func save_records(rec: Dictionary) -> bool:
    var temp: String = FILE_PATH + ".tmp"
    var file := FileAccess.open(temp, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(validated(rec)))
    file.flush()
    file.close()
    return _replace(temp)


## Marks every tier on the boards as reached and raises top tier and best score.
## Nothing is ever lowered.
static func note_state(rec: Dictionary, state: Dictionary) -> Dictionary:
    var out: Dictionary = validated(rec)
    var reached: Array = (out["reached"] as Array).duplicate()
    var top: int = int(out["top_tier"])
    for key in ["a", "b"]:
        var cells: Variant = state.get(key)
        if typeof(cells) != TYPE_ARRAY:
            continue
        for cell in cells:
            if typeof(cell) == TYPE_INT and cell >= 1 and cell <= TOP_TIER:
                var tier: int = int(cell)
                reached[tier] = true
                top = maxi(top, tier)
    var best: int = int(out["best_score"])
    var score: Variant = state.get("score")
    if _whole(score, 0, MAX_COUNT):
        best = maxi(best, int(score))
    out["reached"] = reached
    out["top_tier"] = top
    out["best_score"] = best
    return out


## Tiers (ascending ints) reached in `after` but not in `before`.
static func newly_reached(before: Dictionary, after: Dictionary) -> Array:
    var was: Array = validated(before)["reached"]
    var now: Array = validated(after)["reached"]
    var fresh: Array = []
    for tier in range(1, TOP_TIER + 1):
        if bool(now[tier]) and not bool(was[tier]):
            fresh.append(tier)
    return fresh


## Counts a finished game once per distinct finished board. Undoing out of a
## game over and ending on the same board does not count twice.
static func note_finished(rec: Dictionary, state: Dictionary) -> Dictionary:
    var out: Dictionary = validated(rec)
    if not bool(state.get("over", false)):
        return out
    var key: String = str(state.get("a")) + "|" + str(state.get("b")) + "|" + str(state.get("moves", 0))
    if key == String(out["finished_seen"]):
        return out
    out["games_finished"] = mini(int(out["games_finished"]) + 1, MAX_COUNT)
    out["finished_seen"] = key
    return out


## Number of light tiers reached, 1..8.
static func reached_count(rec: Dictionary) -> int:
    var reached: Array = validated(rec)["reached"]
    var count: int = 0
    for tier in range(1, TOP_TIER + 1):
        if bool(reached[tier]):
            count += 1
    return count


## Progress sentence naming the lowest tier not yet reached.
static func summary_line(rec: Dictionary) -> String:
    var reached: Array = validated(rec)["reached"]
    var count: int = reached_count(rec)
    for tier in range(1, TOP_TIER + 1):
        if not bool(reached[tier]):
            return "%d of %d light tiers reached. Next: %s." % [count, TOP_TIER, Palette.TIER_NAMES[tier]]
    return "All %d light tiers reached." % TOP_TIER


## Lifetime counters on one line.
static func counts_line(rec: Dictionary) -> String:
    var out: Dictionary = validated(rec)
    return "Games finished %d    Best score %d" % [int(out["games_finished"]), int(out["best_score"])]


static func _no_tiers() -> Array:
    var tiers: Array = []
    for _i in range(TOP_TIER + 1):
        tiers.append(false)
    return tiers


## Exactly nine flags, all booleans. Index 0 is unused and always false.
static func _valid_reached(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != TOP_TIER + 1:
        return null
    var source: Array = raw
    var tiers: Array = []
    for i in range(TOP_TIER + 1):
        var flag: Variant = source[i]
        if typeof(flag) != TYPE_BOOL:
            return null
        tiers.append(bool(flag) and i > 0)
    return tiers


static func _replace(temp: String) -> bool:
    var from_path: String = ProjectSettings.globalize_path(temp)
    var to_path: String = ProjectSettings.globalize_path(FILE_PATH)
    if DirAccess.rename_absolute(from_path, to_path) == OK:
        return true
    if FileAccess.file_exists(FILE_PATH):
        DirAccess.remove_absolute(to_path)
    return DirAccess.rename_absolute(from_path, to_path) == OK


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
        return false
    var n: float = float(value)
    return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)
