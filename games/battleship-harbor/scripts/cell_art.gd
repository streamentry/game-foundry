extends Control
## Draws the mark on one chart square: a hull for a ship square, a wave for a water
## note, nothing for an empty square. The shape carries the state, so it still reads
## in grayscale (QA A2). Ships that touch are drawn as one solid navy hull across the
## grid gap. The hull has no deck line, so it never reads as a minus sign.

const GAP: float = 4.0
## Hull thickness as a share of the square: thick enough to read as a hull, not a dash.
const HULL_SHARE: float = 0.72

var mark: int = 0
## Left, right, up, down: true when the neighbouring square is a ship square.
var links: Array = [false, false, false, false]
var hull_color: Color = Color.BLACK
var wave_color: Color = Color.BLACK

func _ready() -> void:
    resized.connect(queue_redraw)

func show_mark(value: int, connected: Array, hull: Color, wave: Color) -> void:
    mark = value
    links = connected
    hull_color = hull
    wave_color = wave
    queue_redraw()

func _draw() -> void:
    if mark == 1:
        _draw_hull()
    elif mark == 2:
        _draw_wave()

func _draw_hull() -> void:
    var side: float = minf(size.x, size.y)
    var origin: Vector2 = (size - Vector2(side, side)) * 0.5
    var thick: float = side * HULL_SHARE
    var radius: float = thick * 0.5
    var left: bool = links[0]
    var right: bool = links[1]
    var up: bool = links[2]
    var down: bool = links[3]
    if not (left or right or up or down):
        # A one-square ship is a rounded block, not a capsule, so it does not look like a button.
        var block := StyleBoxFlat.new()
        block.bg_color = hull_color
        block.set_corner_radius_all(int(round(side * 0.2)))
        var inset: float = (side - thick) * 0.5
        draw_style_box(block, Rect2(origin + Vector2(inset, inset), Vector2(thick, thick)))
        return
    var across: bool = left or right or not (up or down)
    if across:
        var start: float = -GAP if left else radius
        var finish: float = side + GAP if right else side - radius
        var top: float = (side - thick) * 0.5
        draw_rect(Rect2(origin + Vector2(start, top), Vector2(finish - start, thick)), hull_color)
        if not left:
            draw_circle(origin + Vector2(radius, side * 0.5), radius, hull_color)
        if not right:
            draw_circle(origin + Vector2(side - radius, side * 0.5), radius, hull_color)
    else:
        var start_y: float = -GAP if up else radius
        var finish_y: float = side + GAP if down else side - radius
        var left_x: float = (side - thick) * 0.5
        draw_rect(Rect2(origin + Vector2(left_x, start_y), Vector2(thick, finish_y - start_y)), hull_color)
        if not up:
            draw_circle(origin + Vector2(side * 0.5, radius), radius, hull_color)
        if not down:
            draw_circle(origin + Vector2(side * 0.5, side - radius), radius, hull_color)

func _draw_wave() -> void:
    var side: float = minf(size.x, size.y)
    var origin: Vector2 = (size - Vector2(side, side)) * 0.5
    for row in [0.38, 0.62]:
        var points: PackedVector2Array = PackedVector2Array()
        var steps: int = 24
        for step in range(steps + 1):
            var t: float = float(step) / float(steps)
            var x: float = side * (0.2 + 0.6 * t)
            var y: float = side * row + sin(t * TAU * 1.5) * side * 0.05
            points.append(origin + Vector2(x, y))
        draw_polyline(points, wave_color, 2.0, true)
