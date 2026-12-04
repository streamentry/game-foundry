extends RefCounted
## Three-step coach for the first journey board of a fresh install:
## 0 = select a square, 1 = draw a side, 2 = close one loop, 3 = done.
## The step machine is pure; only load_done, save_done and clear touch disk.

const PATH: String = "user://coach.json"
const DONE: int = 3

## Next step for `event` ("select", "draw" or "solved"). Unknown events change nothing.
static func advance(step: int, event: String) -> int:
    if step >= DONE:
        return step
    if step == 0 and event == "select":
        return 1
    if step == 1 and event == "draw":
        return 2
    if event == "solved":
        return DONE
    return step

## True only when the saved file exists, parses and says the coach is done.
static func load_done() -> bool:
    if not FileAccess.file_exists(PATH):
        return false
    var file := FileAccess.open(PATH, FileAccess.READ)
    if file == null:
        return false
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return false
    var value: Variant = parser.data.get("done", false)
    return typeof(value) == TYPE_BOOL and bool(value)

static func save_done() -> void:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Loop Lantern could not save the first-loop coach.")
        return
    file.store_string(JSON.stringify({"done": true}))
    file.close()

static func clear() -> void:
    if FileAccess.file_exists(PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

static func text(step: int) -> String:
    match step:
        0:
            return str(TranslationServer.translate("Tap any square on the board."))
        1:
            return str(TranslationServer.translate("Now tap Top, Right, Bottom or Left to draw that side."))
        2:
            return str(TranslationServer.translate("Close one loop. Each number counts its drawn sides."))
    return ""

static func kicker(step: int) -> String:
    return str(TranslationServer.translate("FIRST LOOP  ·  %d OF 3")) % (step + 1)
