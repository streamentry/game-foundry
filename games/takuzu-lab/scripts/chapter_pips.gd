extends Control
## A small drawn row of pips, one per board in the current journey chapter. Filled disc
## = solved, open ring = not yet solved, extra outer ring = the board on screen.
## Shape carries the state, not colour alone. Not interactive.

const SOLVED := 1
const OPEN := 0
const PIP_RADIUS: float = 6.0
const CURRENT_RADIUS: float = 10.0
const PIP_SPACING: float = 22.0
const RING_WIDTH: float = 2.0
const ARC_POINTS: int = 32

var states: Array = []
var current: int = -1
var ink: Color = Color.BLACK


## Pure: pip states for the chapter that holds `level` (1-based). Boards in the last
## chapter stop at `count`. A board is SOLVED when its number is in `solved`.
static func states_for(level: int, solved: Array, count: int, chapter_size: int) -> Dictionary:
    var result: Dictionary = {"states": [] as Array[int], "current": -1, "first": 0, "solved_count": 0}
    if chapter_size <= 0 or count <= 0 or level < 1 or level > count:
        return result
    var done: Dictionary = {}
    for entry in solved:
        if entry is int:
            done[entry] = true
    var chapter_index: int = int(floor(float(level - 1) / chapter_size))
    var first: int = chapter_index * chapter_size + 1
    var last: int = mini(first + chapter_size - 1, count)
    var list: Array[int] = []
    var solved_count: int = 0
    for number in range(first, last + 1):
        var state: int = SOLVED if done.has(number) else OPEN
        list.append(state)
        solved_count += state
    result["states"] = list
    result["current"] = level - first
    result["first"] = first
    result["solved_count"] = solved_count
    return result


func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    focus_mode = Control.FOCUS_NONE
    custom_minimum_size = Vector2(0, 24)


func show_states(new_states: Array, new_current: int) -> void:
    states = new_states.duplicate()
    current = new_current
    queue_redraw()


## Local centre of the pip at `index`, with the group centred horizontally.
func pip_center(index: int) -> Vector2:
    var group_width: float = float(maxi(states.size() - 1, 0)) * PIP_SPACING
    var left: float = size.x / 2.0 - group_width / 2.0
    return Vector2(left + float(index) * PIP_SPACING, size.y / 2.0)


func _draw() -> void:
    for index in range(states.size()):
        var center: Vector2 = pip_center(index)
        if int(states[index]) == SOLVED:
            draw_circle(center, PIP_RADIUS, ink)
        else:
            draw_arc(center, PIP_RADIUS, 0.0, TAU, ARC_POINTS, ink, RING_WIDTH, true)
        if index == current:
            draw_arc(center, CURRENT_RADIUS, 0.0, TAU, ARC_POINTS, ink, RING_WIDTH, true)
