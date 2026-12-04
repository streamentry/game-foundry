extends Control
## Two rows of ten herbarium cells. A pressed page shows a flattened bloom; an unpressed
## page shows a dotted ring. The two differ by shape, not only by colour. Text lives in a Label.

const Herbarium = preload("res://scripts/herbarium.gd")

const CELL: float = 22.0
const GAP: float = 8.0
const COLUMNS: int = 10
const PETAL_GOLD := Color("#EDC46E")
const INK := Color("#3A1B2B")
const MUTED := Color("#6A4D5C")

var _pages: Array = []


func _init() -> void:
    custom_minimum_size = Vector2(COLUMNS * CELL + (COLUMNS - 1) * GAP, 2.0 * CELL + GAP)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_pages(pages: Array) -> void:
    _pages = pages.duplicate()
    queue_redraw()


func _cell_center(page: int) -> Vector2:
    var column: int = page % COLUMNS
    var row: int = page / COLUMNS
    return Vector2(column * (CELL + GAP) + CELL * 0.5, row * (CELL + GAP) + CELL * 0.5)


func _draw() -> void:
    for page in range(_pages.size()):
        var center: Vector2 = _cell_center(page)
        if _pages[page]:
            _draw_bloom(center, Herbarium.motif_for(page))
        else:
            _draw_dotted_ring(center)


func _draw_bloom(center: Vector2, motif: Dictionary) -> void:
    var petals: int = int(motif["petals"])
    var style: int = int(motif["style"])
    var reach: float = 6.0
    var petal_radius: float = 3.0
    for petal in range(petals):
        var angle: float = -PI * 0.5 + TAU * float(petal) / float(petals)
        var petal_center: Vector2 = center + Vector2(cos(angle), sin(angle)) * reach
        if style == 0:
            draw_circle(petal_center, petal_radius, PETAL_GOLD)
            draw_arc(petal_center, petal_radius, 0.0, TAU, 12, INK, 1.0, true)
        else:
            var diamond := PackedVector2Array([
                petal_center + Vector2(0.0, -petal_radius),
                petal_center + Vector2(petal_radius, 0.0),
                petal_center + Vector2(0.0, petal_radius),
                petal_center + Vector2(-petal_radius, 0.0),
            ])
            draw_colored_polygon(diamond, PETAL_GOLD)
            var outline := diamond.duplicate()
            outline.append(diamond[0])
            draw_polyline(outline, INK, 1.0, true)
    draw_circle(center, 2.5, INK)


func _draw_dotted_ring(center: Vector2) -> void:
    var step: float = TAU / 12.0
    for k in range(12):
        var start: float = k * step + step * 0.2
        draw_arc(center, 8.0, start, start + step * 0.55, 4, MUTED, 1.0, true)
