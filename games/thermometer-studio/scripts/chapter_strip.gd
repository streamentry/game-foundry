extends Control
## Ten miniature thermometers under the chapter line: one per board of the current
## chapter. Solved boards show liquid; the board on screen gets a gold frame.
## Visual only; mouse input passes through.
const Palette = preload("res://scripts/palette.gd")
const Chapters = preload("res://scripts/chapters.gd")
const SLOT_WIDTH: float = 22.0
const BULB_Y: float = 21.0
const BULB_R: float = 5.0
const GLASS_TOP: float = 5.0
const GLASS_HALF: float = 3.0
const OUTLINE: float = 1.5
const LIQUID_BULB_R: float = 3.5
const LIQUID_GLASS_HALF: float = 1.6

## One entry per slot in the chapter: true when that board is solved.
var solved: Array = []
## Slot (0..9) of the board on screen, or -1 when none.
var current: int = -1


func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size = Vector2(0, 28)


func set_state(solved_slots: Array, current_slot: int) -> void:
    solved = solved_slots.duplicate()
    current = current_slot
    queue_redraw()


## Ten solved flags for the chapter that holds `level_index` (0-based).
static func solved_slots(level_index: int, unlocked: int, current_complete: bool, count: int) -> Array:
    var chapter_start: int = (level_index / Chapters.SIZE) * Chapters.SIZE
    var result: Array = []
    for k in range(Chapters.SIZE):
        var b: int = chapter_start + k
        var done: bool = b < count and (b < unlocked - 1 or (b == level_index and current_complete))
        result.append(done)
    return result


## How many boards of the chapter holding `level_index` are solved.
static func summary(level_index: int, unlocked: int, current_complete: bool, count: int) -> int:
    var n: int = 0
    for flag in solved_slots(level_index, unlocked, current_complete, count):
        if flag:
            n += 1
    return n


func _draw() -> void:
    var left: float = (size.x - SLOT_WIDTH * Chapters.SIZE) / 2.0
    for i in range(Chapters.SIZE):
        var cx: float = left + i * SLOT_WIDTH + SLOT_WIDTH / 2.0
        var solved_here: bool = i < solved.size() and bool(solved[i])
        _draw_thermometer(cx, solved_here)
        if i == current:
            var frame := Rect2(cx - SLOT_WIDTH / 2.0 + 2.0, 1.0, SLOT_WIDTH - 4.0, 26.0)
            draw_rect(frame, Palette.FOCUS, false, 2.0)


func _draw_thermometer(cx: float, solved_here: bool) -> void:
    var bulb := Vector2(cx, BULB_Y)
    var cap := Vector2(cx, GLASS_TOP + GLASS_HALF)
    draw_circle(bulb, BULB_R + OUTLINE, Palette.INK)
    draw_rect(Rect2(cx - GLASS_HALF - OUTLINE, cap.y, (GLASS_HALF + OUTLINE) * 2.0, BULB_Y - cap.y), Palette.INK)
    draw_circle(cap, GLASS_HALF + OUTLINE, Palette.INK)
    draw_circle(bulb, BULB_R, Palette.SURFACE)
    draw_rect(Rect2(cx - GLASS_HALF, cap.y, GLASS_HALF * 2.0, BULB_Y - cap.y), Palette.SURFACE)
    draw_circle(cap, GLASS_HALF, Palette.SURFACE)
    if not solved_here:
        return
    draw_circle(bulb, LIQUID_BULB_R, Palette.ACCENT)
    draw_rect(Rect2(cx - LIQUID_GLASS_HALF, cap.y, LIQUID_GLASS_HALF * 2.0, BULB_Y - cap.y), Palette.ACCENT)
    draw_circle(cap, LIQUID_GLASS_HALF, Palette.ACCENT)
