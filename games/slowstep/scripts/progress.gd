extends RefCounted
## Slowstep save file, version 2: settings, the current walk and the gallery,
## stored as seeds and event logs only. A walk is rebuilt by replaying its events
## through the rules, so a corrupt or impossible record falls back to a fresh
## start instead of producing a painting. Version 1 files are migrated.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Painting = preload("res://scripts/painting.gd")

const VERSION: int = 2
const FILE_PATH: String = "user://slowstep_save.json"
const LEGACY_PATH: String = "user://slowstep_v1.json"
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


static func default_settings() -> Dictionary:
    return {"pace": "normal", "text_scale": 1.0, "reduce_motion": false, "intro_seen": false, "high_contrast": false}


static func fresh() -> Dictionary:
    return {
        "version": VERSION,
        "settings": default_settings(),
        "length": Rules.DEFAULT_LENGTH,
        "walk_number": 1,
        "heavy_walks": 0,
        "current": Gallery.blank_record(1, "normal", Rules.DEFAULT_LENGTH),
        "walks": [],
    }


static func validated(raw: Variant) -> Dictionary:
    return _validate(raw)["data"]


## Returns {"data": Dictionary, "ok": bool}. ok is false only when the whole file was
## unusable and a fresh start was substituted; dropped walks or settings still count as ok.
static func _validate(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY:
        return {"data": fresh(), "ok": false}
    var data: Dictionary = raw
    if _whole(data.get("version"), 1, 1):
        var migrated: Variant = _from_v1(data)
        if migrated == null:
            return {"data": fresh(), "ok": false}
        return {"data": migrated, "ok": true}
    if not _whole(data.get("version"), VERSION, VERSION):
        return {"data": fresh(), "ok": false}
    var settings: Dictionary = _clean_settings(data.get("settings"))
    var length: String = _clean_length(data.get("length"))
    var walks: Array = _clean_walks(data.get("walks"))
    var current: Variant = _clean_record(data.get("current"))
    var walk_number: int = 1
    for record in walks:
        walk_number = maxi(walk_number, int(record["n"]))
    if current != null:
        walk_number = maxi(walk_number, int(current["n"]))
    if _whole(data.get("walk_number"), 1, 1000000000):
        walk_number = maxi(walk_number, int(data["walk_number"]))
    if current == null or int(current["n"]) != walk_number:
        current = Gallery.blank_record(walk_number, str(settings["pace"]), length)
    var heavy: int = 0
    if _whole(data.get("heavy_walks"), 0, 1000000):
        heavy = int(data["heavy_walks"])
    return {"ok": true, "data": {
        "version": VERSION,
        "settings": settings,
        "length": length,
        "walk_number": walk_number,
        "heavy_walks": heavy,
        "current": current,
        "walks": walks,
    }}


static func current_state(data: Dictionary) -> Dictionary:
    return Gallery.replay(data["current"])


static func load_saved() -> Dictionary:
    return load_result()["data"]


## Loads the saved walk and says whether an existing save had to be replaced. A missing
## file is a first run, not a recovery; an unreadable, unparsable or unusable file is.
static func load_result() -> Dictionary:
    var path: String = FILE_PATH
    if not FileAccess.file_exists(path) and FileAccess.file_exists(LEGACY_PATH):
        path = LEGACY_PATH
    if not FileAccess.file_exists(path):
        return {"data": fresh(), "recovered": false}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {"data": fresh(), "recovered": true}
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK:
        return {"data": fresh(), "recovered": true}
    var checked: Dictionary = _validate(parser.data)
    return {"data": checked["data"], "recovered": not bool(checked["ok"])}


static func save(data: Dictionary) -> bool:
    var temporary: String = FILE_PATH + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(data))
    file.flush()
    file.close()
    if FileAccess.file_exists(FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE_PATH))
    var ok: bool = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
        ProjectSettings.globalize_path(FILE_PATH)) == OK
    if ok and FileAccess.file_exists(LEGACY_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY_PATH))
    return ok


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= low and v <= high


## Returns a cleaned event list, or null when any entry has the wrong shape.
static func _clean_events(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_ARRAY:
        return null
    var cleaned: Array = []
    for entry in raw:
        if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("k")) != TYPE_STRING:
            return null
        var kind: String = entry["k"]
        if kind not in ["s", "a"]:
            return null
        var t: Variant = entry.get("t")
        if typeof(t) not in [TYPE_FLOAT, TYPE_INT]:
            return null
        cleaned.append({"k": kind, "t": float(t)})
    return cleaned


## Returns a cleaned walk record, or null when any field is wrong or the events are impossible.
static func _clean_record(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_DICTIONARY:
        return null
    var d: Dictionary = raw
    if not _whole(d.get("n"), 1, 1000000000):
        return null
    if not _whole(d.get("seed"), 0, Painting.SEED_RANGE - 1):
        return null
    if typeof(d.get("pace")) != TYPE_STRING or d["pace"] not in Rules.PACES:
        return null
    if not _whole(d.get("target"), Rules.MIN_TARGET, Rules.MAX_TARGET):
        return null
    var events: Variant = _clean_events(d.get("events"))
    if typeof(events) != TYPE_ARRAY:
        return null
    var record: Dictionary = {
        "n": int(d["n"]),
        "seed": int(d["seed"]),
        "pace": str(d["pace"]),
        "target": int(d["target"]),
        "events": events,
    }
    if Gallery.replay(record).is_empty():
        return null
    return record


static func _clean_settings(raw: Variant) -> Dictionary:
    var out: Dictionary = default_settings()
    if typeof(raw) != TYPE_DICTIONARY:
        return out
    var d: Dictionary = raw
    if typeof(d.get("pace")) == TYPE_STRING and d["pace"] in Rules.PACES:
        out["pace"] = d["pace"]
    var scale: Variant = d.get("text_scale")
    if typeof(scale) in [TYPE_FLOAT, TYPE_INT]:
        for option in TEXT_SCALES:
            if is_equal_approx(float(scale), float(option)):
                out["text_scale"] = option
    if typeof(d.get("reduce_motion")) == TYPE_BOOL:
        out["reduce_motion"] = d["reduce_motion"]
    if typeof(d.get("intro_seen")) == TYPE_BOOL:
        out["intro_seen"] = d["intro_seen"]
    if typeof(d.get("high_contrast")) == TYPE_BOOL:
        out["high_contrast"] = d["high_contrast"]
    return out


static func _clean_length(raw: Variant) -> String:
    if typeof(raw) == TYPE_STRING and raw in Rules.LENGTH_ORDER:
        return raw
    return Rules.DEFAULT_LENGTH


static func _clean_walks(raw: Variant) -> Array:
    var out: Array = []
    if typeof(raw) != TYPE_ARRAY:
        return out
    var seen: Dictionary = {}
    for entry in raw:
        var record: Variant = _clean_record(entry)
        if record == null or seen.has(record["n"]):
            continue
        seen[record["n"]] = true
        out.append(record)
    while out.size() > Gallery.LIMIT:
        out.pop_front()
    return out


## Returns the migrated save, or null when the version 1 record is unusable.
static func _from_v1(data: Dictionary) -> Variant:
    var record: Variant = _clean_record({
        "n": 1,
        "seed": data.get("seed"),
        "pace": data.get("pace"),
        "target": data.get("target"),
        "events": data.get("events"),
    })
    if record == null:
        return null
    var out: Dictionary = fresh()
    out["settings"]["pace"] = record["pace"]
    out["length"] = Rules.length_for_target(int(record["target"]))
    out["current"] = record
    return out
