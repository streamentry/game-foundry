extends RefCounted
## Saves settings, unlock progress, failure counts and the one in-progress session
## in user:// JSON. Every field is validated; a bad field falls back to its default.
## A session can be rebuilt from its index and saved fields, so resuming gives
## the same thoughts.

const Rules = preload("res://scripts/note_rules.gd")
const Sessions = preload("res://scripts/sessions.gd")
const Catalog = preload("res://scripts/note_catalog.gd")

const VERSION: int = 2
const FILE_PATH: String = "user://note_and_dissolve_v2.json"
const OLD_PATH: String = "user://note_and_dissolve_v1.json"
const MAX_COUNT: int = 1000000
const MAX_THOUGHTS: int = 400
const TEXT_STEPS: Array = [1.0, 1.25, 1.5]


static func fresh() -> Dictionary:
    return {
        "version": VERSION,
        "settings": {
            "pace": Rules.PACE_SLOW,
            "text_step": 0,
            "reduce_motion": false,
            "high_contrast": false,
            "intro_seen": false,
        },
        "cleared": 0,
        "fails": {},
        "run": {},
    }


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func _number(value: Variant, low: float, high: float) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and v >= low and v <= high


## Returns a clean copy of well-typed data. Wrong-typed fields take their default.
static func validated(raw: Variant) -> Dictionary:
    var out: Dictionary = fresh()
    if typeof(raw) != TYPE_DICTIONARY:
        return out
    var data: Dictionary = raw
    if _whole(data.get("version"), 1, 1):
        return _from_v1(data)
    if not _whole(data.get("version"), VERSION, VERSION):
        return out
    var settings: Variant = data.get("settings")
    if typeof(settings) == TYPE_DICTIONARY:
        out["settings"] = _clean_settings(settings)
    if _whole(data.get("cleared"), 0, Sessions.COUNT):
        out["cleared"] = int(data["cleared"])
    if typeof(data.get("fails")) == TYPE_DICTIONARY:
        out["fails"] = _clean_fails(data["fails"])
    out["run"] = _clean_run(data.get("run"))
    return out


static func _clean_settings(raw: Dictionary) -> Dictionary:
    var base: Dictionary = fresh()["settings"]
    var s: Dictionary = base.duplicate()
    if _whole(raw.get("pace"), Rules.PACE_SLOW, Rules.PACE_NORMAL):
        s["pace"] = int(raw["pace"])
    if _whole(raw.get("text_step"), 0, TEXT_STEPS.size() - 1):
        s["text_step"] = int(raw["text_step"])
    if typeof(raw.get("reduce_motion")) == TYPE_BOOL:
        s["reduce_motion"] = raw["reduce_motion"]
    if typeof(raw.get("high_contrast")) == TYPE_BOOL:
        s["high_contrast"] = raw["high_contrast"]
    if typeof(raw.get("intro_seen")) == TYPE_BOOL:
        s["intro_seen"] = raw["intro_seen"]
    return s


static func _clean_fails(raw: Dictionary) -> Dictionary:
    var out: Dictionary = {}
    for key in raw.keys():
        if typeof(key) != TYPE_STRING or not String(key).is_valid_int():
            continue
        var index: int = int(String(key))
        if index < 0 or index >= Sessions.COUNT or not _whole(raw[key], 1, MAX_COUNT):
            continue
        out[str(index)] = int(raw[key])
    return out


## Returns {} for no run or any run that cannot be resumed exactly.
static func _clean_run(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY or (raw as Dictionary).is_empty():
        return {}
    var r: Dictionary = raw
    if not _whole(r.get("index"), 0, Sessions.COUNT - 1):
        return {}
    if not _whole(r.get("pace"), Rules.PACE_SLOW, Rules.PACE_NORMAL):
        return {}
    var index: int = int(r["index"])
    var total: int = int(Sessions.session(index)["total"])
    if not _number(r.get("elapsed"), 0.0, 1.0e7):
        return {}
    if not _whole(r.get("next"), 0, total):
        return {}
    if not _whole(r.get("next_id"), 1, MAX_COUNT):
        return {}
    if not _whole(r.get("created"), 0, MAX_COUNT) or not _whole(r.get("dissolved"), 0, MAX_COUNT):
        return {}
    if not _whole(r.get("clutter"), 0, Rules.CLUTTER_LIMIT - 1):
        return {}
    if not _number(r.get("held"), 0.0, 1.0e6):
        return {}
    if typeof(r.get("thoughts")) != TYPE_ARRAY:
        return {}
    var thoughts: Array = []
    var ids: Dictionary = {}
    for item in r["thoughts"]:
        var thought: Variant = _clean_thought(item)
        if typeof(thought) != TYPE_DICTIONARY:
            return {}
        var id: int = int(thought["id"])
        if ids.has(id) or id >= int(r["next_id"]) or thoughts.size() >= MAX_THOUGHTS:
            return {}
        ids[id] = true
        thoughts.append(thought)
    return {
        "index": index,
        "pace": int(r["pace"]),
        "elapsed": float(r["elapsed"]),
        "next": int(r["next"]),
        "next_id": int(r["next_id"]),
        "created": int(r["created"]),
        "clutter": int(r["clutter"]),
        "dissolved": int(r["dissolved"]),
        "held": float(r["held"]),
        "thoughts": thoughts,
    }


static func _clean_thought(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_DICTIONARY:
        return null
    var t: Dictionary = raw
    if not _whole(t.get("id"), 1, MAX_COUNT) or not _whole(t.get("gen"), 0, Rules.MAX_GENERATION):
        return null
    if typeof(t.get("label")) != TYPE_STRING or not Catalog.is_known(String(t["label"])):
        return null
    if not _number(t.get("angle"), -1000.0, 1000.0) or not _number(t.get("radius"), 0.0, Rules.EDGE_RADIUS):
        return null
    return {
        "id": int(t["id"]),
        "label": String(t["label"]),
        "gen": int(t["gen"]),
        "angle": float(t["angle"]),
        "radius": float(t["radius"]),
    }


## Version 1 kept a random seed counter. Its pace survives; unlock progress restarts.
static func _from_v1(data: Dictionary) -> Dictionary:
    var out: Dictionary = fresh()
    if _whole(data.get("pace"), Rules.PACE_SLOW, Rules.PACE_NORMAL):
        out["settings"]["pace"] = int(data["pace"])
    return out


static func fails_for(data: Dictionary, index: int) -> int:
    var fails: Dictionary = data["fails"]
    return int(fails.get(str(index), 0))


static func add_fail(data: Dictionary, index: int) -> void:
    var fails: Dictionary = data["fails"]
    fails[str(index)] = mini(MAX_COUNT, fails_for(data, index) + 1)


static func mark_cleared(data: Dictionary, index: int) -> void:
    data["cleared"] = maxi(int(data["cleared"]), mini(Sessions.COUNT, index + 1))


## Snapshot of a live session in the form validated() accepts.
static func run_from_state(index: int, state: Dictionary) -> Dictionary:
    var thoughts: Array = []
    for thought in state["thoughts"]:
        thoughts.append({
            "id": int(thought["id"]),
            "label": String(thought["label"]),
            "gen": int(thought["gen"]),
            "angle": float(thought["angle"]),
            "radius": float(thought["radius"]),
        })
    return {
        "index": index,
        "pace": int(state["pace"]),
        "elapsed": float(state["elapsed"]),
        "next": int(state["next"]),
        "next_id": int(state["next_id"]),
        "created": int(state["created"]),
        "clutter": int(state["clutter"]),
        "dissolved": int(state["dissolved"]),
        "held": float(state["held"]),
        "thoughts": thoughts,
    }


static func load_saved() -> Dictionary:
    if FileAccess.file_exists(FILE_PATH):
        return _read(FILE_PATH)
    if FileAccess.file_exists(OLD_PATH):
        return _read(OLD_PATH)
    return fresh()


static func _read(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return fresh()
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK:
        return fresh()
    return validated(parser.data)


static func save(data: Dictionary) -> bool:
    var temporary: String = FILE_PATH + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(validated(data)))
    file.flush()
    file.close()
    var target: String = ProjectSettings.globalize_path(FILE_PATH)
    if FileAccess.file_exists(FILE_PATH):
        DirAccess.remove_absolute(target)
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), target) == OK


static func delete_all() -> void:
    for path in [FILE_PATH, FILE_PATH + ".tmp", OLD_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
