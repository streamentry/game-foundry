extends Control
## Miniature skyline of a solved board: a 4 x 4 grid of buildings, each as tall as its solved
## height (1 to 4). Only solved tiles get one, so a locked or open board never shows its answer.

const SELF_PATH: String = "res://scripts/skyline_thumb.gd"
const SURFACE_ALT = Color("#EFE5CF")
const INK = Color("#1E2847")
const ACCENT = Color("#EE8E45")
const SIDE: int = 4
const TALLEST: int = 4
const GAP: float = 2.0
const MARGIN: float = 4.0
## Room kept free under the thumbnail for the tile's number and state word.
const STRIP_HEIGHT: float = 44.0

var heights: Array = []


## The 16 solved heights, clamped to 0..4, row by row (for tests and drawing).
static func bar_heights(solution: Array) -> Array:
    var out: Array = []
    for value in solution:
        out.append(clampi(int(value), 0, TALLEST))
    return out


## Puts a skyline above the tile's text strip. The thumbnail ignores the mouse so the tile stays tappable.
static func attach(button: Button, solution: Array) -> Control:
    var thumb = load(SELF_PATH).new()
    thumb.set_board(solution)
    thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
    thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    thumb.offset_left = MARGIN
    thumb.offset_top = MARGIN
    thumb.offset_right = -MARGIN
    thumb.offset_bottom = -(STRIP_HEIGHT + MARGIN)
    button.add_child(thumb)
    return thumb


func set_board(solution: Array) -> void:
    heights = bar_heights(solution)
    queue_redraw()


func _draw() -> void:
    if heights.size() < SIDE * SIDE:
        return
    var side: float = minf(size.x, size.y)
    var origin: Vector2 = (size - Vector2(side, side)) * 0.5
    draw_rect(Rect2(origin, Vector2(side, side)), SURFACE_ALT, true)
    var cell: float = side / float(SIDE)
    var max_bar: float = cell - GAP * 2.0
    for row in range(SIDE):
        for col in range(SIDE):
            var height: int = int(heights[row * SIDE + col])
            if height <= 0:
                continue
            var bar_height: float = max_bar * float(height) / float(TALLEST)
            var bottom: float = origin.y + (row + 1) * cell - GAP
            var left: float = origin.x + col * cell + GAP
            var fill: Color = ACCENT if height == TALLEST else INK
            draw_rect(Rect2(left, bottom - bar_height, max_bar, bar_height), fill, true)
