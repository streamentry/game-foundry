extends RefCounted
## First-board coach: three quiet steps on clearing 1 for a new player. The rules are pure;
## the only saved data is a tiny user:// flag, so the progress save is never touched.

const PATH: String = "user://coach.json"
const DONE: int = 3


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func text_for(step: int) -> String:
    match step:
        0:
            return _t("Step 1 of 3: tap the square beside a pine to pitch a tent.")
        1:
            return _t("Step 2 of 3: tap a square twice to mark grass. Grass means no tent fits there.")
        2:
            return _t("Step 3 of 3: match every number. Hint helps any time.")
    return ""


## True when `value` appears at some index where the previous marks did not have it.
static func _gained(prev_marks: Array, marks: Array, value: int) -> bool:
    for i in range(mini(prev_marks.size(), marks.size())):
        if int(marks[i]) == value and int(prev_marks[i]) != value:
            return true
    return false


## Steps only move forward: 0 tent placed, 1 grass marked, 2 until solved, 3 done.
static func advance(step: int, prev_marks: Array, marks: Array, solved: bool) -> int:
    if step >= DONE:
        return step
    if solved:
        return DONE
    if step == 0 and _gained(prev_marks, marks, 1):
        return 1
    if step == 1 and _gained(prev_marks, marks, 2):
        return 2
    return step


## Only for a new player on the first clearing. Progress.fresh() starts with unlocked = 1,
## and solving any board raises it, so unlocked above 1 means a returning player.
static func should_show(done: bool, state: Dictionary, in_daily: bool) -> bool:
    if done or in_daily:
        return false
    return int(state.get("level", -1)) == 0 and int(state.get("unlocked", 1)) <= 1


static func load_done() -> bool:
    if not FileAccess.file_exists(PATH):
        return false
    var file := FileAccess.open(PATH, FileAccess.READ)
    if file == null:
        return false
    var json := JSON.new()
    if json.parse(file.get_as_text()) != OK or typeof(json.data) != TYPE_DICTIONARY:
        return false
    var value: Variant = (json.data as Dictionary).get("done", false)
    return typeof(value) == TYPE_BOOL and value


static func save_done() -> bool:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"done": true}))
    file.close()
    return true
