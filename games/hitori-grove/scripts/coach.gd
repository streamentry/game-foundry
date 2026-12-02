extends RefCounted
## Pure step logic for the first-run coach. No nodes, no file IO.
## Steps: 0 = shade, 1 = keep, 2 = finish, 3 = done.

const STEP_SHADE := 0
const STEP_KEEP := 1
const STEP_FINISH := 2
const STEP_DONE := 3

const STEP_TEXT := [
    "Tap a number that repeats in its row or column to shade it.",
    "Tap a square again to mark one you will keep.",
    "Finish the board: no repeats, no touching shades, one white path.",
]


static func text_for(step: int) -> String:
    if step >= STEP_SHADE and step <= STEP_FINISH:
        return String(STEP_TEXT[step])
    return ""


static func advance(step: int, event: String) -> int:
    var current := clampi(step, STEP_SHADE, STEP_DONE)
    if event == "skip" or event == "solve":
        return STEP_DONE
    if event == "shade" and current == STEP_SHADE:
        return STEP_KEEP
    if event == "keep" and current == STEP_KEEP:
        return STEP_FINISH
    return current


static func event_for(old_mark: int, new_mark: int, solved_now: bool) -> String:
    if solved_now:
        return "solve"
    if new_mark == 1 and old_mark != 1:
        return "shade"
    if new_mark == 2 and old_mark != 2:
        return "keep"
    return ""


static func should_show(coach_done: bool, level_index: int, in_daily: bool) -> bool:
    return not coach_done and level_index == 0 and not in_daily
