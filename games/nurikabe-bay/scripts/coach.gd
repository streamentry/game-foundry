extends RefCounted
## Three-step first-bay coach. Pure step rules plus a small local save of the step.
const PATH: String = "user://nurikabe_coach.json"
const STEP_SEA: int = 1
const STEP_LAND: int = 2
const STEP_SOLVE: int = 3
const DONE: int = 4


## Moves the coach forward on the real actions it teaches. A clue cell never counts.
static func advance(step: int, entries: Array, known: Dictionary, solved: bool) -> int:
    if step >= DONE:
        return step
    if solved:
        return DONE
    var has_sea: bool = false
    var has_land: bool = false
    for i in range(entries.size()):
        if known.has(i):
            continue
        var value: int = int(entries[i])
        if value == 1:
            has_sea = true
        elif value == 2:
            has_land = true
    var next: int = step
    if next == STEP_SEA and has_sea:
        next = STEP_LAND
    if next == STEP_LAND and has_land:
        next = STEP_SOLVE
    return next


static func text_for(step: int) -> String:
    if step == STEP_SEA:
        return TranslationServer.translate("Tip 1 of 3: Tap a blank square once. It turns to sea (≈).")
    if step == STEP_LAND:
        return TranslationServer.translate("Tip 2 of 3: Tap a sea square again to make it land (◆). Each number grows an island that many squares big.")
    if step == STEP_SOLVE:
        return TranslationServer.translate("Tip 3 of 3: Give every number its island and keep the sea joined up. Hint shows where to look.")
    return ""


static func load_step() -> int:
    if not FileAccess.file_exists(PATH):
        return STEP_SEA
    var file := FileAccess.open(PATH, FileAccess.READ)
    if file == null:
        return STEP_SEA
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return STEP_SEA
    var raw: Variant = (parser.data as Dictionary).get("step", null)
    if typeof(raw) not in [TYPE_INT, TYPE_FLOAT]:
        return STEP_SEA
    var value: float = float(raw)
    if floorf(value) != value or value < float(STEP_SEA) or value > float(DONE):
        return STEP_SEA
    return int(value)


static func save_step(step: int) -> void:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Nurikabe Bay coach progress could not be saved locally.")
        return
    file.store_string(JSON.stringify({"step": step}))
    file.close()
