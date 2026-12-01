extends Control
## Custom-drawn ink-wash painting. The page starts as blank paper. Each walk step
## paints the next piece of the picture: clean steps ink it, loose steps wash it in
## grey, and smudged steps leave a grey blot where the piece would have gone.
## main.gd passes plain data in; this script only draws and counts touch gestures.
## Touches are accepted here, so the page never scrolls under the painting.

const Palette = preload("res://scripts/palette.gd")
const Painting = preload("res://scripts/painting.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")
const ARC_STEPS: int = 12
const INSET: float = 3.0   # keeps ink strokes and caps inside the 2 px frame

var landscape: Dictionary = {}
var strokes: Array = []
var smudges: Array = []
var ramp: float = 1.0
var motion: bool = true
var gesture_count: int = 0
var _frame: StyleBoxFlat = null
var _outline: StyleBoxFlat = null


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _frame = ThemeBuilder.frame_box()
    _outline = ThemeBuilder.frame_outline()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch or event is InputEventScreenDrag:
        gesture_count += 1
        accept_event()


func _draw() -> void:
    var area: Vector2 = size
    draw_style_box(_frame, Rect2(Vector2.ZERO, area))
    var pieces: Array = landscape.get("pieces", [])
    var newest: int = strokes.size() - 1
    for position in range(strokes.size()):
        var stroke: Dictionary = strokes[position]
        var index: int = int(stroke["index"])
        var outcome: String = str(stroke["outcome"])
        if outcome == "smudge" or index >= pieces.size():
            continue
        var fade: float = ramp if (motion and position == newest) else 1.0
        _draw_piece(pieces[index], area, fade, outcome == "clean")
    for mark in smudges:
        _draw_blot(mark, area)
    _mask_corners(area)
    draw_style_box(_outline, Rect2(Vector2.ZERO, area))


## The painting is drawn square, so its fills would poke out past the rounded frame.
## Paint the four corner areas outside the frame's arc with the page colour.
func _mask_corners(area: Vector2) -> void:
    var r: float = float(ThemeBuilder.CORNER)
    var corners: Array = [
        [Vector2.ZERO, Vector2(r, r), PI, 1.5 * PI],
        [Vector2(area.x, 0.0), Vector2(area.x - r, r), 1.5 * PI, 2.0 * PI],
        [area, Vector2(area.x - r, area.y - r), 0.0, 0.5 * PI],
        [Vector2(0.0, area.y), Vector2(r, area.y - r), 0.5 * PI, PI],
    ]
    for corner in corners:
        var pts := PackedVector2Array([corner[0]])
        for step in range(ARC_STEPS + 1):
            var a: float = lerpf(float(corner[2]), float(corner[3]), float(step) / ARC_STEPS)
            pts.append(corner[1] + Vector2(cos(a), sin(a)) * r)
        draw_colored_polygon(pts, Palette.PAPER)


## Loose: a pale wash only. Clean: the same wash plus a dark 3.5 px ink line.
func _draw_piece(piece: Dictionary, area: Vector2, fade: float, inked: bool) -> void:
    var fill: PackedVector2Array = _scaled(piece["fill"], area)
    if fill.size() >= 3:
        var wash_alpha: float = 0.22 if inked else 0.3
        draw_colored_polygon(fill, Color(Palette.WASH, wash_alpha * fade))
    var line: PackedVector2Array = _scaled(piece["line"], area)
    if inked and line.size() >= 2:
        draw_polyline(line, Color(Palette.INK, fade), 3.5, true)


## A smudge is a grey blot with a caution ring, so it reads without colour.
func _draw_blot(mark: Dictionary, area: Vector2) -> void:
    var pts: PackedVector2Array = _scaled(Painting.blot_points(mark), area)
    draw_colored_polygon(pts, Color(Palette.WASH, 0.9))
    var centre: Vector2 = INSET * Vector2.ONE + Vector2(float(mark["x"]), float(mark["y"])) * (area - 2.0 * INSET * Vector2.ONE)
    var radius: float = float(mark["radius"]) * (area.x - 2.0 * INSET)
    draw_arc(centre, radius * 1.3, 0.0, TAU, 28, Color(Palette.CAUTION, 0.8), 2.0, true)


func _scaled(points: Array, area: Vector2) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in points:
        out.append(INSET * Vector2.ONE + Vector2(p) * (area - 2.0 * INSET * Vector2.ONE))
    return out


func _tone(tone: String) -> Color:
    match tone:
        "ink":
            return Palette.INK
        "moss":
            return Palette.MOSS
        "mist":
            return Palette.MIST
    return Palette.WASH
