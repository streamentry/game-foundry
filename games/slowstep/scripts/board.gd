extends Control
## Custom-drawn ink-wash board. main.gd passes plain data in; this script only draws.
## Shape cues: clean strokes are solid and dark, loose strokes are thin, and
## smudges are pale wide marks inside a ring. Colour is never the only cue.

const PAPER: Color = Color("efebe1")
const INK: Color = Color("2b2f33")
const WASH: Color = Color("7d8f99")
const MOSS: Color = Color("6f7f5f")
const CAUTION: Color = Color("9c5a3c")

var landscape: Dictionary = {}
var strokes: Array = []
var smudges: Array = []
var ramp: float = 1.0


func _draw() -> void:
    var area: Vector2 = size
    draw_rect(Rect2(Vector2.ZERO, area), PAPER)
    _draw_landscape(area)
    _draw_strokes(area)
    _draw_smudges(area)
    draw_rect(Rect2(Vector2.ZERO, area), INK, false, 2.0)


func _draw_landscape(area: Vector2) -> void:
    if landscape.is_empty():
        return
    var layers: Array = landscape["ridges"]
    for layer_index in range(layers.size()):
        var outline: PackedVector2Array = PackedVector2Array()
        for point in layers[layer_index]:
            outline.append(point * area)
        outline.append(Vector2(area.x, area.y))
        outline.append(Vector2(0.0, area.y))
        draw_colored_polygon(outline, Color(WASH, 0.16 + 0.12 * layer_index))
    for band in landscape["mist"]:
        var top: Vector2 = Vector2(float(band["x"]), float(band["y"])) * area
        draw_rect(Rect2(top, Vector2(float(band["w"]) * area.x, 0.05 * area.y)),
            Color(1.0, 1.0, 1.0, float(band["a"])))
    var trail: PackedVector2Array = PackedVector2Array()
    for point in landscape["path"]:
        trail.append(point * area)
    draw_polyline(trail, Color(INK, 0.3), 4.0, true)
    for tree in landscape["trees"]:
        var base: Vector2 = Vector2(float(tree["x"]), float(tree["y"])) * area
        var height: float = float(tree["h"]) * area.y
        var crown: PackedVector2Array = PackedVector2Array([
            base + Vector2(0.0, -height),
            base + Vector2(-height * 0.35, 0.0),
            base + Vector2(height * 0.35, 0.0),
        ])
        draw_colored_polygon(crown, Color(MOSS, 0.85))


func _draw_strokes(area: Vector2) -> void:
    var newest: int = strokes.size() - 1
    for stroke in strokes:
        var centre: Vector2 = Vector2(float(stroke["x"]), float(stroke["y"])) * area
        var angle: float = float(stroke["angle"])
        var half: Vector2 = Vector2(cos(angle), sin(angle)) * float(stroke["length"]) * area.x * 0.5
        var alpha: float = ramp if int(stroke["index"]) == newest else 1.0
        var outcome: String = str(stroke["outcome"])
        if outcome == "clean":
            draw_line(centre - half, centre + half, Color(INK, alpha), 5.0, true)
        elif outcome == "loose":
            draw_line(centre - half, centre + half, Color(WASH, alpha), 2.0, true)
        else:
            draw_line(centre - half, centre + half, Color(WASH, 0.35 * alpha), 10.0, true)


func _draw_smudges(area: Vector2) -> void:
    for mark in smudges:
        var centre: Vector2 = Vector2(float(mark["x"]), float(mark["y"])) * area
        var radius: float = float(mark["radius"]) * area.x
        draw_circle(centre, radius, Color(CAUTION, 0.12))
        draw_arc(centre, radius, 0.0, TAU, 28, Color(CAUTION, 0.7), 2.0, true)
