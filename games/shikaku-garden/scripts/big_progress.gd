extends RefCounted
## Local save for the big gardens. Each size and level keeps its own open garden, so changing
## either never loses work. Only the garden's number and the player's rectangles are stored:
## the garden itself is made again from its number.
const SafeFile = preload("res://scripts/safe_file.gd")
const Factory = preload("res://scripts/big_factory.gd")
const Solver = preload("res://scripts/big_solver.gd")
const PATH: String = "user://big_gardens.json"
const VERSION: int = 1
const LAST_NUMBER: int = 999999


static func fresh() -> Dictionary:
    return {"version": VERSION, "recipe": Factory.RECIPE, "open": false, "size": 0, "level": 0, "grown": 0, "plots": {}}


static func plot_key(size: int, level: int) -> String:
    return "%d-%d" % [size, level]


static func plot(data: Dictionary) -> Dictionary:
    var key: String = plot_key(data["size"], data["level"])
    if not data["plots"].has(key):
        data["plots"][key] = {"number": 1, "rects": [], "done": false}
    return data["plots"][key]


static func _whole(value: Variant, low: int, high: int) -> bool:
    return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
        and floorf(float(value)) == float(value) and float(value) >= low and float(value) <= high


## Reads anything and returns a usable save. A damaged part is dropped; the rest is kept.
static func validated(raw: Variant) -> Dictionary:
    var data: Dictionary = fresh()
    if typeof(raw) != TYPE_DICTIONARY or not _whole(raw.get("version"), VERSION, VERSION):
        return data
    data["open"] = raw.get("open") is bool and raw["open"]
    for entry in [["size", Factory.SIZES.size() - 1], ["level", Factory.LEVELS - 1], ["grown", 1 << 30]]:
        if _whole(raw.get(entry[0]), 0, entry[1]):
            data[entry[0]] = int(raw[entry[0]])
    if typeof(raw.get("plots")) != TYPE_DICTIONARY:
        return data
    var same_recipe: bool = _whole(raw.get("recipe"), Factory.RECIPE, Factory.RECIPE)
    for size in range(Factory.SIZES.size()):
        for level in range(Factory.LEVELS):
            var saved: Variant = raw["plots"].get(plot_key(size, level))
            if typeof(saved) != TYPE_DICTIONARY or not _whole(saved.get("number"), 1, LAST_NUMBER):
                continue
            data["plots"][plot_key(size, level)] = {"number": int(saved["number"]),
                "rects": _rects(saved.get("rects")) if same_recipe else [],
                "done": same_recipe and saved.get("done") is bool and saved["done"]}
    return data


static func _rects(raw: Variant) -> Array:
    var out: Array = []
    if typeof(raw) != TYPE_ARRAY:
        return out
    for item in raw:
        if typeof(item) != TYPE_ARRAY or item.size() != 4 \
                or item.any(func(part: Variant) -> bool: return not _whole(part, 0, 12)):
            return []
        out.append(item.map(func(part: Variant) -> int: return int(part)))
    return out


## The saved rectangles that are legal on this garden, or none of them.
static func rects_for(puzzle: Dictionary, saved: Array) -> Array:
    return saved.duplicate(true) if Solver.placed_ok(puzzle, saved) else []


static func load_saved() -> Dictionary:
    if not FileAccess.file_exists(PATH):
        return fresh()
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
        return fresh()
    return validated(json.data)


static func save(data: Dictionary) -> bool:
    return SafeFile.write_text(PATH, JSON.stringify(data))


static func clear_all() -> void:
    if FileAccess.file_exists(PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
