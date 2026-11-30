extends RefCounted
## Pure rules for Levels, practice and a five-round UTC daily set.
## Daily percentages are append-only for that day's scored first attempts.
## Levels unlock in order: level N+1 opens once level N is passed. Best error per level is kept.

const LevelData = preload("res://scripts/level_data.gd")

const VERSION: int = 2
const DAILY_ROUNDS: int = 5
const MAX_SEED: int = 2000000000
const COUNT: int = LevelData.COUNT


static func fresh(day: String, practice_seed: int) -> Dictionary:
    return {
        "version": VERSION,
        "mode": "levels",
        "practice_seed": clampi(practice_seed, 1, MAX_SEED),
        "practice_percent": -1.0,
        "practice_cut": [0.0, 0.0],
        "daily_day": day,
        "daily_index": 0,
        "daily_percents": [],
        "daily_cuts": [],
        "level_index": 0,
        "level_best": _unset_levels(),
        "level_attempt": [],
    }


static func restore(raw: Variant, day: String, fallback_seed: int) -> Dictionary:
    var fallback: Dictionary = fresh(day, fallback_seed)
    if typeof(raw) != TYPE_DICTIONARY:
        return fallback
    var saved: Dictionary = raw
    if saved.get("version", 0) != VERSION:
        return fallback
    if saved.get("mode", "") not in ["levels", "daily", "practice"]:
        return fallback
    if not _valid_whole(saved.get("practice_seed", null), 1, MAX_SEED):
        return fallback
    if saved["practice_seed"] < 1 or saved["practice_seed"] > MAX_SEED:
        return fallback
    if not _valid_percent(saved.get("practice_percent", null), true):
        return fallback
    if not _valid_cut(saved.get("practice_cut", null)):
        return fallback
    if typeof(saved.get("daily_cuts", null)) != TYPE_ARRAY:
        return fallback
    if typeof(saved.get("daily_day", null)) != TYPE_STRING:
        return fallback
    if not _valid_whole(saved.get("daily_index", null), 0, DAILY_ROUNDS - 1):
        return fallback
    if typeof(saved.get("daily_percents", null)) != TYPE_ARRAY:
        return fallback
    var cuts: Array = saved["daily_cuts"]
    if cuts.size() != saved["daily_percents"].size():
        return fallback
    for cut in cuts:
        if not _valid_cut(cut):
            return fallback
    var day_index: int = saved["daily_index"]
    var percents: Array = saved["daily_percents"]
    if day_index < 0 or day_index >= DAILY_ROUNDS:
        return fallback
    if percents.size() < day_index or percents.size() > day_index + 1:
        return fallback
    for percentage in percents:
        if not _valid_percent(percentage):
            return fallback
    # JSON parsers may decode whole numbers as floats. Normalize after validation.
    saved["version"] = VERSION
    saved["practice_seed"] = int(saved["practice_seed"])
    saved["daily_index"] = int(saved["daily_index"])
    if saved["daily_day"] != day:
        saved["daily_day"] = day
        saved["daily_index"] = 0
        saved["daily_percents"] = []
        saved["daily_cuts"] = []
    _restore_levels(saved)
    return saved


## Saves written before Levels existed have no level fields. Missing or bad level data
## resets only the level path; practice and daily progress are kept.
static func _restore_levels(saved: Dictionary) -> void:
    var raw_best: Variant = saved.get("level_best", null)
    var best: Array = []
    for i in range(COUNT):
        var value: float = -1.0
        if typeof(raw_best) == TYPE_ARRAY and raw_best.size() == COUNT and _valid_error(raw_best[i]):
            value = float(raw_best[i])
        best.append(value)
    saved["level_best"] = best

    var attempt: Array = []
    var raw_attempt: Variant = saved.get("level_attempt", null)
    if typeof(raw_attempt) == TYPE_ARRAY and raw_attempt.size() == 3 \
            and _valid_percent(raw_attempt[0]) and _valid_cut([raw_attempt[1], raw_attempt[2]]):
        attempt = [float(raw_attempt[0]), float(raw_attempt[1]), float(raw_attempt[2])]

    var index: int = 0
    if _valid_whole(saved.get("level_index", null), 0, COUNT - 1):
        index = int(saved["level_index"])
    if index > frontier_index(saved):
        # A saved index past the unlock frontier is not reachable by play; clamp it.
        index = frontier_index(saved)
        attempt = []
    saved["level_index"] = index
    saved["level_attempt"] = attempt


static func _unset_levels() -> Array:
    var values: Array = []
    for i in range(COUNT):
        values.append(-1.0)
    return values


static func _valid_error(value: Variant) -> bool:
    if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
        return false
    var number: float = float(value)
    return is_finite(number) and number >= 0.0 and number <= 50.0


static func _valid_whole(value: Variant, minimum: int, maximum: int) -> bool:
    if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
        return false
    var number: float = float(value)
    if not is_finite(number):
        return false
    return number >= float(minimum) and number <= float(maximum) and floorf(number) == number


static func _valid_cut(value: Variant) -> bool:
    if typeof(value) != TYPE_ARRAY or value.size() != 2:
        return false
    for member in value:
        if typeof(member) not in [TYPE_FLOAT, TYPE_INT]:
            return false
        if not is_finite(float(member)):
            return false
    return absf(float(value[0])) <= 90.0 and absf(float(value[1])) <= 0.26


static func _valid_percent(value: Variant, allow_unset: bool = false) -> bool:
    if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
        return false
    var number: float = float(value)
    if allow_unset and number == -1.0:
        return true
    return is_finite(number) and number >= 0.0 and number <= 100.0


static func daily_seed(day: String, index: int) -> int:
    # The same date and round always produce the same shape worldwide.
    return int(day.replace("-", "")) * 73 + index * 65537 + 41


static func is_levels(state: Dictionary) -> bool:
    return state["mode"] == "levels"


## Levels use fixed shapes from level_data.gd, not a seed. Returns 0 for them.
static func current_seed(state: Dictionary) -> int:
    if state["mode"] == "levels":
        return 0
    if state["mode"] == "daily":
        return daily_seed(state["daily_day"], state["daily_index"])
    return state["practice_seed"]


static func revealed(state: Dictionary) -> bool:
    if state["mode"] == "levels":
        return state["level_attempt"].size() == 3
    if state["mode"] == "practice":
        return state["practice_percent"] >= 0.0
    return state["daily_percents"].size() > state["daily_index"]


static func current_percent(state: Dictionary) -> float:
    if not revealed(state):
        return -1.0
    if state["mode"] == "levels":
        return float(state["level_attempt"][0])
    if state["mode"] == "daily":
        return float(state["daily_percents"][state["daily_index"]])
    return float(state["practice_percent"])


static func current_cut(state: Dictionary) -> Array:
    if not revealed(state):
        return [0.0, 0.0]
    if state["mode"] == "levels":
        return [state["level_attempt"][1], state["level_attempt"][2]]
    if state["mode"] == "daily":
        return state["daily_cuts"][state["daily_index"]]
    return state["practice_cut"]


static func record_cut(state: Dictionary, percentage: float, angle: float = 0.0, offset: float = 0.0) -> bool:
    if revealed(state) or not _valid_percent(percentage) or not _valid_cut([angle, offset]):
        return false
    if state["mode"] == "levels":
        state["level_attempt"] = [percentage, angle, offset]
        var error: float = absf(50.0 - percentage)
        var best: Array = state["level_best"]
        var index: int = state["level_index"]
        if best[index] < 0.0 or error < best[index]:
            best[index] = error
        state["level_best"] = best
    elif state["mode"] == "daily":
        var results: Array = state["daily_percents"]
        results.append(percentage)
        state["daily_percents"] = results
        state["daily_cuts"].append([angle, offset])
    else:
        state["practice_percent"] = percentage
        state["practice_cut"] = [angle, offset]
    return true


static func switch_mode(state: Dictionary, mode: String, day: String) -> void:
    if mode not in ["levels", "daily", "practice"]:
        return
    if state["daily_day"] != day:
        state["daily_day"] = day
        state["daily_index"] = 0
        state["daily_percents"] = []
        state["daily_cuts"] = []
    state["mode"] = mode


## Target for a level: the largest allowed distance from an even split, in points.
static func target_for(index: int) -> float:
    return float(LevelData.LEVELS[clampi(index, 0, COUNT - 1)]["target"])


static func level_name(index: int) -> String:
    return str(LevelData.LEVELS[clampi(index, 0, COUNT - 1)]["name"])


static func current_target(state: Dictionary) -> float:
    return target_for(state["level_index"])


static func level_passed(state: Dictionary, index: int) -> bool:
    var best: float = state["level_best"][index]
    return best >= 0.0 and best <= target_for(index)


## Best absolute error for a level in points; -1.0 when no cut has been recorded yet.
static func level_best_error(state: Dictionary, index: int) -> float:
    return float(state["level_best"][clampi(index, 0, COUNT - 1)])


static func passed_count(state: Dictionary) -> int:
    var count: int = 0
    for index in range(COUNT):
        if level_passed(state, index):
            count += 1
    return count


## First level not yet passed, capped at the last level. Levels above it stay locked.
static func frontier_index(state: Dictionary) -> int:
    for index in range(COUNT):
        if not level_passed(state, index):
            return index
    return COUNT - 1


## One mark per level for the journey strip: "passed", "current", "open" or "locked". Pure, no UI.
static func journey_marks(state: Dictionary) -> Array:
    var frontier: int = frontier_index(state)
    var marks: Array = []
    for index in range(COUNT):
        if level_passed(state, index):
            marks.append("passed")
        elif index == state["level_index"] and state["mode"] == "levels":
            marks.append("current")
        elif index <= frontier:
            marks.append("open")
        else:
            marks.append("locked")
    return marks


static func can_go_back(state: Dictionary) -> bool:
    return state["mode"] == "levels" and state["level_index"] > 0


## Next is offered only after a shown result that passes (or a level already passed).
static func can_advance(state: Dictionary) -> bool:
    return state["mode"] == "levels" and revealed(state) \
        and level_passed(state, state["level_index"]) and state["level_index"] < COUNT - 1


static func level_previous(state: Dictionary) -> bool:
    if not can_go_back(state):
        return false
    state["level_index"] -= 1
    state["level_attempt"] = []
    return true


static func advance(state: Dictionary, next_seed: int) -> bool:
    if not revealed(state):
        return false
    if state["mode"] == "levels":
        if not can_advance(state):
            return false
        state["level_index"] += 1
        state["level_attempt"] = []
    elif state["mode"] == "daily":
        if state["daily_index"] == DAILY_ROUNDS - 1:
            return false
        state["daily_index"] += 1
    else:
        state["practice_seed"] = clampi(next_seed, 1, MAX_SEED)
        state["practice_percent"] = -1.0
        state["practice_cut"] = [0.0, 0.0]
    return true


static func retry(state: Dictionary) -> bool:
    if state["mode"] == "levels":
        if not revealed(state):
            return false
        state["level_attempt"] = []
        return true
    if state["mode"] != "practice" or not revealed(state):
        return false
    state["practice_percent"] = -1.0
    state["practice_cut"] = [0.0, 0.0]
    return true


## The uncut line saved for today's round, as [angle, offset], or [] when the saved line
## is for another round index or shape seed, or is not a reachable line. Never trusted as is.
static func pending_line(raw: Dictionary, index: int, seed: int) -> Array:
    if not _valid_whole(raw.get("daily_index", null), 0, DAILY_ROUNDS - 1) or int(raw["daily_index"]) != index:
        return []
    if not _valid_whole(raw.get("seed", null), 1, MAX_SEED) or int(raw["seed"]) != seed:
        return []
    var angle: Variant = raw.get("angle", null)
    var offset: Variant = raw.get("offset", null)
    if typeof(angle) not in [TYPE_INT, TYPE_FLOAT] or typeof(offset) not in [TYPE_INT, TYPE_FLOAT]:
        return []
    if not is_finite(float(angle)) or not is_finite(float(offset)):
        return []
    if absf(float(angle)) > 90.0 or absf(float(offset)) > 0.26 + 0.000001:
        return []
    return [float(angle), float(offset)]


static func daily_complete(state: Dictionary) -> bool:
    return state["daily_percents"].size() == DAILY_ROUNDS


static func average_daily_score(state: Dictionary) -> float:
    var percents: Array = state["daily_percents"]
    if percents.is_empty():
        return 0.0
    var total: float = 0.0
    for percentage in percents:
        total += 100.0 - 2.0 * absf(50.0 - float(percentage))
    return total / float(percents.size())


## One eye score per completed daily round, in round order. Pure, no UI.
static func daily_scores(state: Dictionary) -> Array:
    var scores: Array = []
    for percentage in state["daily_percents"]:
        scores.append(int(roundf(100.0 - 2.0 * absf(50.0 - float(percentage)))))
    return scores
