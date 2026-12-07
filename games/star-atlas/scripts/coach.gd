extends RefCounted
## First-board coach (Star Atlas): three short steps over journey board 1. Each step
## advances only when the player does the thing it teaches. Afterwards it never
## shows again. Pure step logic plus one saved number in user://coach.json.

const PATH: String = "user://coach.json"
const DONE: int = 3


static func step_text(step: int) -> String:
    if step == 0:
        return TranslationServer.translate("Tap any square to place a star.")
    if step == 1:
        return TranslationServer.translate("Tap a star again to make it a dot: a note that no star goes there.")
    if step == 2:
        return TranslationServer.translate("One star in every row, column and region. Stars never touch.")
    return ""


## Next step after one tap that changed a square from old_value to new_value.
static func advance(step: int, old_value: int, new_value: int, solved: bool) -> int:
    if solved:
        return DONE
    if step == 0 and new_value == 1:
        return 1
    if step == 1 and old_value == 1 and new_value == 2:
        return 2
    return step


## The coach shows only while unfinished, on journey board 1 and not on today's board.
static func visible_on(step: int, daily: bool, level: int) -> bool:
    return step < DONE and not daily and level == 0


static func load_step() -> int:
    if not FileAccess.file_exists(PATH):
        return 0
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
        return 0
    var data: Variant = json.data
    if typeof(data) != TYPE_DICTIONARY:
        return 0
    var value: Variant = data.get("step", 0)
    if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
        return 0
    return clampi(int(value), 0, DONE)


static func save_step(step: int) -> void:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Star Atlas could not save its coach progress.")
        return
    file.store_string(JSON.stringify({"step": clampi(step, 0, DONE)}))
    file.close()


static func clear() -> void:
    if FileAccess.file_exists(PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
