extends RefCounted
## First-board coach: three short steps that advance only on real player actions.
## Pure state (no nodes, no timers). Events that do not fit the current step are ignored.
const STEPS: Array = [
    "Tap a pen or a numbered endpoint.",
    "Tap squares beside it to paint a path.",
    "Join every pair and cover every square.",
]
var step: int = 0
var done: bool = false

## Applies one player event ("pen", "paint" or "solve"). Returns true if the state changed.
func advance(event: String) -> bool:
    if done:
        return false
    if event == "solve":
        done = true
        return true
    if step == 0 and event == "pen":
        step = 1
        return true
    if step == 1 and event == "paint":
        step = 2
        return true
    return false

## The current instruction for the player, or "" once the coach is finished.
func text() -> String:
    if done:
        return ""
    var step_text: String = TranslationServer.translate(STEPS[step])
    return TranslationServer.translate("Step %d of 3: %s") % [step + 1, step_text]

## The player dismissed the coach.
func skip() -> void:
    done = true
