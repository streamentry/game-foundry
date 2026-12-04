extends RefCounted
## Reads a clue's state from the drawn sides around it, so the board can show
## progress by shape as well as colour.

const Rules = preload("res://scripts/rules.gd")

## Returns "none" (no clue), "open" (fewer drawn sides than the clue),
## "done" (exactly the clue) or "over" (more drawn sides than the clue).
static func state(level: Dictionary, entries: Array, cell: int) -> String:
    var clue: int = int(level["clues"][cell])
    if clue < 0:
        return "none"
    var drawn: int = 0
    for edge in Rules.cell_edges(level, cell):
        drawn += int(entries[edge])
    if drawn < clue:
        return "open"
    if drawn == clue:
        return "done"
    return "over"
