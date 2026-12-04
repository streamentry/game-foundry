extends Control
## Chapter trail strip: one mark per board in the current chapter. Solved marks are filled,
## unsolved marks are hollow rings, and the current board has a square frame, so no state
## depends on colour alone.

const TRAIL := Color("#A8711C")
const INK := Color("#22393E")
const OUTLINE := Color("#B9B6AD")
const SIDE_PADDING := 16.0
const RADIUS := 7.0
const CURRENT_HALF := 11.0

var marks: Array = []


func _init() -> void:
    custom_minimum_size = Vector2(0, 32)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_marks(new_marks: Array) -> void:
    marks = new_marks.duplicate()
    queue_redraw()


func _mark_x(index: int, count: int) -> float:
    if count == 1:
        return size.x * 0.5
    var span: float = maxf(0.0, size.x - SIDE_PADDING * 2.0)
    return SIDE_PADDING + span * float(index) / float(count - 1)


func _draw() -> void:
    var count: int = marks.size()
    if count == 0:
        return
    var mid: float = size.y * 0.5
    var xs: PackedFloat32Array = PackedFloat32Array()
    for i in range(count):
        xs.append(_mark_x(i, count))
    for i in range(count - 1):
        var both_solved: bool = marks[i]["solved"] and marks[i + 1]["solved"]
        var color: Color = TRAIL if both_solved else OUTLINE
        var width: float = 3.0 if both_solved else 2.0
        var start: float = xs[i] + _inset(marks[i])
        var finish: float = xs[i + 1] - _inset(marks[i + 1])
        draw_line(Vector2(start, mid), Vector2(finish, mid), color, width, true)
    for i in range(count):
        _draw_mark(Vector2(xs[i], mid), marks[i])


## Distance from a mark's centre to the edge of what is drawn for it.
func _inset(mark: Dictionary) -> float:
    return CURRENT_HALF if mark["current"] else RADIUS


func _draw_mark(centre: Vector2, mark: Dictionary) -> void:
    if mark["solved"]:
        draw_circle(centre, RADIUS, TRAIL)
        draw_arc(centre, RADIUS, 0.0, TAU, 32, INK, 1.5, true)
    else:
        draw_arc(centre, RADIUS, 0.0, TAU, 32, INK, 2.0, true)
    if mark["current"]:
        var frame := Rect2(centre - Vector2(CURRENT_HALF, CURRENT_HALF), Vector2(CURRENT_HALF * 2.0, CURRENT_HALF * 2.0))
        draw_rect(frame, INK, false, 2.0)
