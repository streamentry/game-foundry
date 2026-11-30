extends Control
## Draws one board square as part of a linen-textured board: a solid fill is the filled
## mark (no glyph), a drawn cross is the crossed mark, and an empty square carries only
## a faint basket weave. A thin 2 px guide sits on every fifth line inside the grid (never on
## the outer frame), so the 5-line blocks read at a glance. Shapes carry the state, so filled,
## crossed and empty stay distinct in grayscale (QA A2).

const WEAVE_BLOCK: float = 4.0
const RULE: float = 2.0
const GAP: float = 4.0
const CROSS_INSET: float = 15.0
const TOP: int = 0
const RIGHT: int = 1
const BOTTOM: int = 2
const LEFT: int = 3

var mark: int = 0
## Heavy rules on this square's sides, as [top, right, bottom, left] booleans.
var heavy: Array = [false, false, false, false]
var weave_color: Color = Color.BLACK
var rule_color: Color = Color.BLACK
var cross_color: Color = Color.BLACK

func _ready() -> void:
    resized.connect(queue_redraw)

func configure(heavy_sides: Array, weave: Color, rule: Color, cross: Color) -> void:
    heavy = heavy_sides
    weave_color = weave
    rule_color = rule
    cross_color = cross
    queue_redraw()

func show_mark(value: int) -> void:
    mark = value
    queue_redraw()

func _draw() -> void:
    var side_x: float = size.x
    var side_y: float = size.y
    if mark != 1:
        _draw_weave(side_x, side_y)
    if mark == 2:
        var inset: float = CROSS_INSET
        draw_line(Vector2(inset, inset), Vector2(side_x - inset, side_y - inset), cross_color, 2.0, true)
        draw_line(Vector2(side_x - inset, inset), Vector2(inset, side_y - inset), cross_color, 2.0, true)
    if heavy[TOP]:
        draw_rect(Rect2(0.0, -GAP * 0.5 - RULE * 0.5, side_x, RULE), rule_color)
    if heavy[BOTTOM]:
        draw_rect(Rect2(0.0, side_y + GAP * 0.5 - RULE * 0.5, side_x, RULE), rule_color)
    if heavy[LEFT]:
        draw_rect(Rect2(-GAP * 0.5 - RULE * 0.5, 0.0, RULE, side_y), rule_color)
    if heavy[RIGHT]:
        draw_rect(Rect2(side_x + GAP * 0.5 - RULE * 0.5, 0.0, RULE, side_y), rule_color)

## Basket weave: alternating blocks of short horizontal and vertical threads, drawn
## faintly, so the square reads as cloth rather than as graph paper.
func _draw_weave(side_x: float, side_y: float) -> void:
    var block: int = 0
    var y: float = 0.0
    while y < side_y:
        var x: float = 0.0
        var column: int = 0
        while x < side_x:
            var across: bool = (block + column) % 2 == 0
            var end_x: float = minf(x + WEAVE_BLOCK, side_x)
            var end_y: float = minf(y + WEAVE_BLOCK, side_y)
            if across:
                draw_line(Vector2(x, y + 1.0), Vector2(end_x, y + 1.0), weave_color, 1.0)
                draw_line(Vector2(x, y + 3.0), Vector2(end_x, y + 3.0), weave_color, 1.0)
            else:
                draw_line(Vector2(x + 1.0, y), Vector2(x + 1.0, end_y), weave_color, 1.0)
                draw_line(Vector2(x + 3.0, y), Vector2(x + 3.0, end_y), weave_color, 1.0)
            x += WEAVE_BLOCK
            column += 1
        y += WEAVE_BLOCK
        block += 1
