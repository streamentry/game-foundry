extends RefCounted
## First-board coach: three tips that advance on real actions. Pure rules plus a tiny local save.
## No timer, no network. Players who already unlocked board 3 or more never see it.

const PATH: String = "user://odd_bloom_coach.json"
const STEP_LOOK: int = 1
const STEP_SOLVE: int = 2
const STEP_NEXT: int = 3
const DONE: int = 4


## The next tip step. Never goes backwards; a step at DONE stays DONE.
static func advance(step: int, tried_count: int, solved: bool, moved_on: bool) -> int:
    if step >= DONE:
        return step
    if moved_on:
        return DONE
    if solved:
        return maxi(step, STEP_NEXT)
    if tried_count > 0:
        return maxi(step, STEP_SOLVE)
    return step


static func text_for(step: int) -> String:
    if step == STEP_LOOK:
        return TranslationServer.translate("Tip 1 of 3: Look over the flowers. One differs in petals, rings, leaves, petal shape or centre. Tap it.")
    if step == STEP_SOLVE:
        return TranslationServer.translate("Tip 2 of 3: A wrong pick only gets a cross. Keep looking, or press Hint to narrow it down.")
    if step == STEP_NEXT:
        return TranslationServer.translate("Tip 3 of 3: Found it. Next blooms opens the next pattern.")
    return ""


static func _valid_step(value: Variant) -> bool:
    if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
        return false
    var number: float = float(value)
    return is_finite(number) and floorf(number) == number and number >= STEP_LOOK and number <= DONE


static func load_step() -> int:
    if not FileAccess.file_exists(PATH):
        return STEP_LOOK
    var file := FileAccess.open(PATH, FileAccess.READ)
    if file == null:
        return STEP_LOOK
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return STEP_LOOK
    var data: Dictionary = parser.data
    if not _valid_step(data.get("step")):
        return STEP_LOOK
    return int(float(data["step"]))


static func save_step(step: int) -> void:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Odd Bloom could not save the first-board tips locally; play can continue.")
        return
    file.store_string(JSON.stringify({"step": step}))
    file.close()


static func should_show(step: int, unlocked: int, round_index: int, in_side_trip: bool) -> bool:
    return step < DONE and unlocked <= 2 and round_index == 0 and not in_side_trip
