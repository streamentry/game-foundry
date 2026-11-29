extends Control
## Custom-drawn ink-wash painting. The page starts as blank paper. Each walk step
## paints the next piece of the picture: clean steps ink it, loose steps wash it in
## grey, and smudged steps leave a grey blot where the piece would have gone.
## main.gd passes plain data in; this script only draws and counts touch gestures.
## Touches are accepted here, so the page never scrolls under the painting.

const Palette = preload("res://scripts/palette.gd")
const Painting = preload("res://scripts/painting.gd")

var landscape: Dictionary = {}
var strokes: Array = []
var smudges: Array = []
var ramp: float = 1.0
var motion: bool = true
var gesture_count: int = 0


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch or event is InputEventScreenDrag:
        gesture_count += 1
        accept_event()


func _draw() -> void:
    var area: Vector2 = size
    draw_rect(Rect2(Vector2.ZERO, area), Palette.PAPER)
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
    draw_rect(Rect2(Vector2.ZERO, area), Palette.INK, false, 2.0)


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
    var centre: Vector2 = Vector2(float(mark["x"]), float(mark["y"])) * area
    var radius: float = float(mark["radius"]) * area.x
    draw_arc(centre, radius * 1.3, 0.0, TAU, 28, Color(Palette.CAUTION, 0.8), 2.0, true)


func _scaled(points: Array, area: Vector2) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in points:
        out.append(Vector2(p) * area)
    return out


func _tone(tone: String) -> Color:
    match tone:
        "ink":
            return Palette.INK
        "moss":
            return Palette.MOSS
        "mist":
            return Color(1.0, 1.0, 1.0)
    return Palette.WASH
