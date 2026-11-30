extends Control
## Hearth wall: one tile per journey board, twenty tiles per row (two chapters per row).
## A solved tile has a cage tint and an ink mark, so solved and empty tiles differ by
## shape as well as colour. Static drawing only: no tweens, no timers.

const Milestones = preload("res://scripts/milestones.gd")
const COLUMNS := 20
const GAP := 3.0
const MIN_SIDE := 10
const MAX_SIDE := 22
const TINTS := [Color("#EEDCD3"), Color("#F5E9D2"), Color("#E0E8D7"),
    Color("#E3E4EE"), Color("#F1DFE7"), Color("#E6E2D9")]
const OUTLINE := Color("#C9B3A4")
const INK := Color("#4A1E14")
const ACCENT := Color("#A8401E")

## One entry per tile: {"index", "solved", "current"}.
var data: Array = []


func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Pure: one entry per journey board, index 0 up to count - 1.
static func tiles(solved: Dictionary, current: int, count: int) -> Array:
    var out: Array = []
    for i in range(count):
        out.append({"index": i, "solved": solved.has(str(i)), "current": i == current})
    return out


## Reads the shared milestone record without changing it. solved_count() forces the
## helper's lazy load first; the duplicate is a private copy for drawing.
static func solved_keys() -> Dictionary:
    Milestones.solved_count()
    return Milestones._solved.duplicate()


## Tile side in pixels for a given wall width, clamped to a readable range.
static func tile_side(width: float) -> int:
    var side: int = int(floorf((width - GAP * (COLUMNS - 1)) / COLUMNS))
    return clampi(side, MIN_SIDE, MAX_SIDE)


func set_tiles(new_data: Array) -> void:
    data = new_data
    _relayout()


func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        _relayout()


func _relayout() -> void:
    var rows: int = int(ceili(float(data.size()) / COLUMNS))
    var side: int = tile_side(size.x)
    custom_minimum_size.y = rows * side + GAP * maxi(rows - 1, 0) if rows > 0 else 0.0
    queue_redraw()


func _draw() -> void:
    if data.is_empty():
        return
    var side: int = tile_side(size.x)
    var step: float = side + GAP
    var grid_width: float = COLUMNS * side + GAP * (COLUMNS - 1)
    var origin := Vector2((size.x - grid_width) / 2.0, 0.0)
    var mark: int = roundi(side * 0.3)
    var inset: float = floorf((side - mark) / 2.0)
    for tile in data:
        var index: int = int(tile["index"])
        var pos: Vector2 = origin + Vector2((index % COLUMNS) * step, int(index / COLUMNS) * step)
        var rect := Rect2(pos, Vector2(side, side))
        if tile["solved"]:
            draw_rect(rect, TINTS[index % TINTS.size()])
            draw_rect(rect, OUTLINE, false, 1.0)
            draw_rect(Rect2(pos + Vector2(inset, inset), Vector2(mark, mark)), INK)
        else:
            draw_rect(rect, OUTLINE, false, 1.0)
        if tile["current"]:
            draw_rect(rect.grow(2.0), ACCENT, false, 2.0)
