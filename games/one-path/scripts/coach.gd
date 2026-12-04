extends RefCounted
## First-board coach: three tips that advance on the real actions they teach.
## Pure rules plus a small persistence layer. Shown only on the first journey board.

const PATH: String = "user://one_path_coach.json"
const DONE: int = 3
const MAX_UNLOCKED_FOR_COACH: int = 3


static func _default_state() -> Dictionary:
    return {"step": 0, "dismissed": false}


static func load_state() -> Dictionary:
    if not FileAccess.file_exists(PATH):
        return _default_state()
    var file := FileAccess.open(PATH, FileAccess.READ)
    if file == null:
        return _default_state()
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return _default_state()
    var data: Dictionary = parser.data
    var raw_step: Variant = data.get("step", null)
    var raw_dismissed: Variant = data.get("dismissed", null)
    if typeof(raw_step) != TYPE_INT and typeof(raw_step) != TYPE_FLOAT:
        return _default_state()
    if typeof(raw_dismissed) != TYPE_BOOL:
        return _default_state()
    var number: float = float(raw_step)
    if number != floorf(number) or number < 0.0 or number > float(DONE):
        return _default_state()
    return {"step": int(number), "dismissed": bool(raw_dismissed)}


static func save_state(s: Dictionary) -> void:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file == null:
        push_warning("One Path coach progress could not be saved; it applies for this session.")
        return
    var clean: Dictionary = {
        "step": clampi(int(s.get("step", 0)), 0, DONE),
        "dismissed": bool(s.get("dismissed", false)),
    }
    file.store_string(JSON.stringify(clean))
    file.close()


static func should_show(s: Dictionary, level: int, unlocked: int, in_daily: bool) -> bool:
    if bool(s.get("dismissed", false)):
        return false
    if int(s.get("step", 0)) >= DONE:
        return false
    return level == 0 and unlocked < MAX_UNLOCKED_FOR_COACH and not in_daily


## Returns a new state; the input is never changed. Steps only move forward.
static func advance(s: Dictionary, event: String) -> Dictionary:
    var step: int = int(s.get("step", 0))
    if event == "first_dot":
        step = maxi(step, 1)
    elif event == "first_line":
        step = maxi(step, 2)
    elif event == "solved":
        step = DONE
    return {"step": clampi(step, 0, DONE), "dismissed": bool(s.get("dismissed", false))}


static func text_for(step: int) -> String:
    if step == 0:
        return TranslationServer.translate("Tap any dot to begin.")
    if step == 1:
        return TranslationServer.translate("Now tap a dot joined to it by a line.")
    if step == 2:
        return TranslationServer.translate("Use every line once. Dots can be revisited, and Undo is free.")
    return ""


static func dismiss(s: Dictionary) -> Dictionary:
    return {"step": int(s.get("step", 0)), "dismissed": true}
