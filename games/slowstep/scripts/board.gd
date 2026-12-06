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
## Finishing seal: lower-right of the painting, tilted, settling from 1.25x to 1.0x.
const SEAL_X: float = 0.86
const SEAL_Y: float = 0.84
const SEAL_SIZE: float = 0.055
const SEAL_MIN_RADIUS: float = 14.0
const SEAL_TILT: float = -PI / 30.0   # minus 6 degrees
const SEAL_START_SCALE: float = 1.25

var landscape: Dictionary = {}
var strokes: Array = []
var smudges: Array = []
var ramp: float = 1.0
var motion: bool = true
var sealed: bool = false
var seal_number: int = 0
var seal_ramp: float = 1.0
var gesture_count: int = 0
## High-contrast marks: darker wash, heavier ink line and ring (Menu toggle).
var high_contrast: bool = false:
    set(value):
        high_contrast = value
        _build_frames()
        queue_redraw()
var _frame: StyleBoxFlat = null
var _outline: StyleBoxFlat = null


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_frames()


func _build_frames() -> void:
    _frame = ThemeBuilder.frame_box(high_contrast)
    _outline = ThemeBuilder.frame_outline(high_contrast)


## Pure helpers for the active mark values; normal values match the original visuals exactly.
func loose_wash_alpha() -> float:
    return 0.55 if high_contrast else 0.3


func clean_wash_alpha() -> float:
    return 0.35 if high_contrast else 0.22


func ink_width() -> float:
    return 4.5 if high_contrast else 3.5


func ring_width() -> float:
    return 3.0 if high_contrast else 2.0


func blot_alpha() -> float:
    return 0.95 if high_contrast else 0.9


func _wash_colour() -> Color:
    return Palette.HC_WASH if high_contrast else Palette.WASH


func _ink_colour() -> Color:
    return Palette.HC_INK if high_contrast else Palette.INK


func _paper_colour() -> Color:
    return Palette.HC_PAPER if high_contrast else Palette.PAPER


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
        var fade: float = eased_fade(ramp) if (motion and position == newest) else 1.0
        _draw_piece(pieces[index], area, fade, outcome == "clean")
    for mark in smudges:
        _draw_blot(mark, area)
    if sealed:
        _draw_seal(area)
    _mask_corners(area)
    draw_style_box(_outline, Rect2(Vector2.ZERO, area))


## Ease-out fade for the newest stroke: 1 - (1 - r)^2. Exactly 1.0 once the ramp is complete.
func eased_fade(r: float) -> float:
    var x: float = clampf(r, 0.0, 1.0)
    if x >= 1.0:
        return 1.0
    return 1.0 - (1.0 - x) * (1.0 - x)


## Scale of the seal: 1.25 at the start of its ramp, easing to exactly 1.0.
func seal_scale() -> float:
    if seal_ramp >= 1.0:
        return 1.0
    var x: float = clampf(seal_ramp, 0.0, 1.0)
    return lerpf(SEAL_START_SCALE, 1.0, 1.0 - (1.0 - x) * (1.0 - x))


## A round moss chop with the walk number cut into it in paper colour. Drawn in local
## coordinates under a transform that carries the centre, tilt and scale.
func _draw_seal(area: Vector2) -> void:
    var centre: Vector2 = Vector2(area.x * SEAL_X, area.y * SEAL_Y)
    var radius: float = maxf(SEAL_MIN_RADIUS, SEAL_SIZE * minf(area.x, area.y))
    draw_set_transform(centre, SEAL_TILT, Vector2.ONE * seal_scale())
    draw_circle(Vector2.ZERO, radius, Color(Palette.MOSS, 0.85))
    draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Palette.MOSS, 2.0, true)
    var font: Font = ThemeBuilder.bold_font()
    var label: String = str(seal_number)
    var font_size: int = int(maxf(12.0, radius * 0.9))
    var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    var baseline: float = (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
    draw_string(font, Vector2(-width * 0.5, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _paper_colour())
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
        draw_colored_polygon(pts, _paper_colour())


## Loose: a pale wash only. Clean: the same wash plus a dark ink line (3.5 px, 4.5 px in high contrast).
func _draw_piece(piece: Dictionary, area: Vector2, fade: float, inked: bool) -> void:
    var fill: PackedVector2Array = _scaled(piece["fill"], area)
    if fill.size() >= 3:
        var wash_alpha: float = clean_wash_alpha() if inked else loose_wash_alpha()
        draw_colored_polygon(fill, Color(_wash_colour(), wash_alpha * fade))
    var line: PackedVector2Array = _scaled(piece["line"], area)
    if inked and line.size() >= 2:
        draw_polyline(line, Color(_ink_colour(), fade), ink_width(), true)


## A smudge is a grey blot with a caution ring, so it reads without colour.
func _draw_blot(mark: Dictionary, area: Vector2) -> void:
    var pts: PackedVector2Array = _scaled(Painting.blot_points(mark), area)
    draw_colored_polygon(pts, Color(_wash_colour(), blot_alpha()))
    var centre: Vector2 = INSET * Vector2.ONE + Vector2(float(mark["x"]), float(mark["y"])) * (area - 2.0 * INSET * Vector2.ONE)
    var radius: float = float(mark["radius"]) * (area.x - 2.0 * INSET)
    var ring_alpha: float = 1.0 if high_contrast else 0.8
    draw_arc(centre, radius * 1.3, 0.0, TAU, 28, Color(Palette.CAUTION, ring_alpha), ring_width(), true)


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
