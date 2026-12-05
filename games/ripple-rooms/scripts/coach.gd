extends RefCounted
## First-board coach: three steps that advance only on real actions. Pure, no scene.
## Steps: 0 select a square, 1 place a number, 2 finish a room, 3 done.
const DONE: int = 3

static func advance(step: int, event: String) -> int:
    var current: int = clampi(step, 0, DONE)
    if current >= DONE:
        return DONE
    if event == "select" and current == 0:
        return 1
    if event == "place" and current < 2:
        return 2
    if event == "room":
        return DONE
    return current

static func text(step: int) -> String:
    match clampi(step, 0, DONE):
        0:
            return TranslationServer.translate("Tap an empty square.")
        1:
            return TranslationServer.translate("Now tap a number below.")
        2:
            return TranslationServer.translate("Fill every square of one room to see it ripple.")
    return ""
