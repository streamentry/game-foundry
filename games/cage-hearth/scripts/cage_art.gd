extends Control
## One square of the board. Draws the cage outline on the sides that border another
## cage or the board edge, so each cage reads as one thick continuous line around its
## group (no borders between squares of the same cage). The cage target sits in the
## top-left square of its cage. A selected square gets an inner frame, which is a
## different shape from any cage outline, so selection never reads as a cage edge.

const LINE: float = 4.0
const FRAME: float = 3.0
const TARGET_PX: int = 16

var sides: Array = [false, false, false, false]
var selected: bool = false
var line_color: Color = Color.BLACK
var caption: Label

func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption = Label.new()
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.position = Vector2(6, 2)
    caption.add_theme_font_size_override("font_size", TARGET_PX)
    add_child(caption)

func _ready() -> void:
    resized.connect(queue_redraw)

## sides: top, right, bottom, left; true where the neighbour is in another cage or off the board.
## ink colours the outline and frame; text_ink colours the target (always full ink for contrast).
func show_cell(boundary: Array, is_selected: bool, target_text: String, ink: Color, text_ink: Color) -> void:
    sides = boundary
    selected = is_selected
    line_color = ink
    caption.text = target_text
    caption.visible = target_text != ""
    caption.add_theme_color_override("font_color", text_ink)
    caption.add_theme_color_override("font_focus_color", text_ink)
    caption.add_theme_color_override("font_hover_pressed_color", text_ink)
    queue_redraw()

func _draw() -> void:
    var side_x: float = size.x
    var side_y: float = size.y
    var half: float = LINE * 0.5
    if sides[0]:
        draw_rect(Rect2(-half, -half, side_x + LINE, LINE), line_color)
    if sides[1]:
        draw_rect(Rect2(side_x - half, -half, LINE, side_y + LINE), line_color)
    if sides[2]:
        draw_rect(Rect2(-half, side_y - half, side_x + LINE, LINE), line_color)
    if sides[3]:
        draw_rect(Rect2(-half, -half, LINE, side_y + LINE), line_color)
    if selected:
        _draw_frame(side_x, side_y)

## The inner frame stops short of the target caption in the top-left corner, so a
## long target (at Larger text) never sits on the frame line.
func _draw_frame(side_x: float, side_y: float) -> void:
    var inset: float = 7.0
    var x0: float = inset
    var y0: float = inset
    var x1: float = side_x - inset
    var y1: float = side_y - inset
    var points: PackedVector2Array = PackedVector2Array()
    if caption.visible:
        var cap_size: Vector2 = caption.get_combined_minimum_size()
        points.append(Vector2(caption.position.x + cap_size.x + 3.0, y0))
        points.append(Vector2(x1, y0))
        points.append(Vector2(x1, y1))
        points.append(Vector2(x0, y1))
        points.append(Vector2(x0, caption.position.y + cap_size.y + 2.0))
    else:
        points.append(Vector2(x0, y0))
        points.append(Vector2(x1, y0))
        points.append(Vector2(x1, y1))
        points.append(Vector2(x0, y1))
        points.append(Vector2(x0, y0))
    draw_polyline(points, line_color, FRAME, true)
