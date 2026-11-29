extends Control
## Custom-drawn tea stall: a lantern, the guest, a counter, a teacup when calm, and the openness track.
## Shapes and position carry meaning as well as colour: the opening threshold has a diamond
## marker, the storm cell is dark amber at the far left, and the pointer is a triangle.

const STORM_AT: int = -3
const TRACK_TOP: int = 6
const PAPER: Color = Color("#F6F0E4")
const CELL_EMPTY: Color = Color("#D8CCB6")
const CELL_FILL: Color = Color("#2E6F6A")
const CELL_STORM: Color = Color("#A4561A")
const COUNTER: Color = Color("#C9B79B")
const INK: Color = Color("#22203A")
const GUEST: Color = Color("#4B4870")
const LANTERN_LIT: Color = Color("#E0A24A")
const CUP: Color = Color("#FFFFFF")

var view: Dictionary = {}


func set_view(next_view: Dictionary) -> void:
    view = next_view
    queue_redraw()


func _draw() -> void:
    var area: Vector2 = get_size()
    draw_rect(Rect2(Vector2.ZERO, area), PAPER)
    if view.is_empty():
        return
    var counter_y: float = area.y * 0.78
    _draw_track(area)
    _draw_lantern(area, counter_y)
    _draw_guest(area, counter_y)
    draw_rect(Rect2(0.0, counter_y, area.x, area.y - counter_y), COUNTER)
    draw_line(Vector2(0.0, counter_y), Vector2(area.x, counter_y), INK, 4.0)
    if int(view.get("calm", 0)) > 0:
        _draw_teacup(area, counter_y)


func _draw_track(area: Vector2) -> void:
    var cells: int = TRACK_TOP - STORM_AT + 1
    var cell_w: float = (area.x - 32.0) / float(cells)
    var openness: int = int(view.get("openness", 0))
    var threshold: int = int(view.get("threshold", 0))
    for i in range(cells):
        var value: int = STORM_AT + i
        var rect := Rect2(16.0 + float(i) * cell_w + 2.0, 14.0, cell_w - 4.0, 18.0)
        var color: Color = CELL_EMPTY
        if value <= STORM_AT:
            color = CELL_STORM
        elif value <= openness:
            color = CELL_FILL
        draw_rect(rect, color)
        if value == threshold:
            var cx: float = rect.get_center().x
            draw_colored_polygon(PackedVector2Array([
                Vector2(cx, 0.0), Vector2(cx + 6.0, 6.0), Vector2(cx, 12.0), Vector2(cx - 6.0, 6.0)
            ]), INK)
    var clamped: int = clampi(openness, STORM_AT, TRACK_TOP)
    var px: float = 16.0 + float(clamped - STORM_AT) * cell_w + cell_w * 0.5
    draw_colored_polygon(PackedVector2Array([Vector2(px, 36.0), Vector2(px - 7.0, 46.0), Vector2(px + 7.0, 46.0)]), INK)


func _draw_lantern(area: Vector2, counter_y: float) -> void:
    var lit: bool = bool(view.get("over", false)) == false
    var center := Vector2(area.x * 0.18, counter_y * 0.52)
    draw_line(Vector2(center.x, 56.0), Vector2(center.x, center.y - 20.0), INK, 2.0)
    draw_circle(center, 20.0, LANTERN_LIT if lit else CELL_EMPTY)
    draw_arc(center, 26.0, 0.0, TAU, 24, INK, 2.0)


func _draw_guest(area: Vector2, counter_y: float) -> void:
    var outcome: String = String(view.get("outcome", ""))
    var center_x: float = area.x * 0.7
    var head := Vector2(center_x, counter_y * 0.56)
    draw_rect(Rect2(center_x - 34.0, head.y + 24.0, 68.0, counter_y - head.y - 24.0), GUEST)
    draw_circle(head, 22.0, GUEST)
    draw_circle(head + Vector2(-8.0, -4.0), 2.5, INK)
    draw_circle(head + Vector2(8.0, -4.0), 2.5, INK)
    var warm: bool = int(view.get("openness", 0)) >= int(view.get("threshold", 0)) - 1 or outcome == "revealed"
    if warm:
        draw_arc(head + Vector2(0.0, 6.0), 9.0, 0.2, PI - 0.2, 10, INK, 3.0)
    else:
        draw_line(head + Vector2(-9.0, 10.0), head + Vector2(9.0, 10.0), INK, 3.0)


func _draw_teacup(area: Vector2, counter_y: float) -> void:
    var base := Vector2(area.x * 0.42, counter_y - 4.0)
    draw_rect(Rect2(base.x - 11.0, base.y - 14.0, 22.0, 14.0), CUP)
    draw_rect(Rect2(base.x - 11.0, base.y - 14.0, 22.0, 14.0), INK, false, 2.0)
    draw_arc(base + Vector2(13.0, -7.0), 5.0, -PI * 0.5, PI * 0.5, 8, INK, 2.0)
