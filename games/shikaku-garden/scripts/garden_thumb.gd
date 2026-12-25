extends Control
## Miniature of a solved garden: its finished beds drawn as coloured blocks on a paper square,
## with the number and state word on a paper strip below. Only solved gardens get one, so a
## locked, open or unfinished garden never shows its solution.

const Factory = preload("res://scripts/level_factory.gd")
const Display = preload("res://scripts/display.gd")
const SELF_PATH: String = "res://scripts/garden_thumb.gd"
const PAPER = Color("#F7F7EF")
const INK = Color("#293C36")
const GRID_STROKE = Color("#BDCFC1")
const TILE_SIZE := Vector2(72, 116)
const MARGIN: float = 4.0
## Two lines of 16 px text, and the extra they need with Larger text.
const STRIP_HEIGHT: float = 46.0
const LARGE_TEXT_EXTRA: float = 12.0
const OUTLINE_INSET: float = 2.0
const OUTLINE_WIDTH: float = 2.0

var size_n: int = 0
var rects: Array = []
var palette: Array = []


## Counts the squares that the beds cover inside a size_n x size_n garden. A square covered
## twice sets overlap; beds is the number of rectangles given.
static func thumb_cells(side: int, bed_rects: Array) -> Dictionary:
    var seen: Dictionary = {}
    var overlap := false
    for bed in bed_rects:
        for r in range(int(bed[0]), int(bed[0]) + int(bed[2])):
            for c in range(int(bed[1]), int(bed[1]) + int(bed[3])):
                if r < 0 or c < 0 or r >= side or c >= side:
                    continue
                var key := Vector2i(r, c)
                if seen.has(key):
                    overlap = true
                seen[key] = true
    return {"covered": seen.size(), "overlap": overlap, "beds": bed_rects.size()}


## Turns a map tile into a solved-garden tile: the thumbnail sits above a paper strip that
## carries the number and word, and the button's own text is cleared so nothing doubles up.
static func attach(button: Button, index: int, number: int, word: String, colors: Array) -> void:
    button.text = ""
    var extra: float = LARGE_TEXT_EXTRA if Display.large_text else 0.0
    var strip_height: float = STRIP_HEIGHT + extra
    button.custom_minimum_size = TILE_SIZE + Vector2(0, extra)
    var thumb = load(SELF_PATH).new()
    thumb.size_n = int(Factory.make(index)["size"])
    thumb.rects = Factory.solution(index)
    thumb.palette = colors
    thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    thumb.offset_left = MARGIN
    thumb.offset_top = MARGIN
    thumb.offset_right = -MARGIN
    thumb.offset_bottom = -(strip_height + MARGIN)
    # The picture is only paint: the tap belongs to the button under it.
    thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(thumb)

    var strip := Panel.new()
    var style := StyleBoxFlat.new()
    style.bg_color = PAPER
    style.set_corner_radius_all(6)
    strip.add_theme_stylebox_override("panel", style)
    strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    strip.offset_left = MARGIN
    strip.offset_right = -MARGIN
    strip.offset_top = -(strip_height + MARGIN)
    strip.offset_bottom = -MARGIN
    button.add_child(strip)

    var label := Label.new()
    label.text = "%d\n%s" % [number, word]
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 16)
    label.add_theme_constant_override("line_spacing", -2)
    label.add_theme_color_override("font_color", INK)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    strip.add_child(label)


func _draw() -> void:
    if size_n <= 0:
        return
    var side: float = minf(size.x, size.y)
    var origin: Vector2 = (size - Vector2(side, side)) * 0.5
    var board := Rect2(origin, Vector2(side, side))
    draw_rect(board, PAPER, true)
    draw_rect(board, GRID_STROKE, false, 1.0)
    var cell: float = side / float(size_n)
    for i in range(rects.size()):
        var bed: Array = rects[i]
        var area := Rect2(origin + Vector2(float(bed[1]), float(bed[0])) * cell,
            Vector2(float(bed[3]), float(bed[2])) * cell)
        var fill: Color = palette[i % palette.size()] if not palette.is_empty() else GRID_STROKE
        draw_rect(area, fill, true)
        draw_rect(area.grow(-OUTLINE_INSET), INK, false, OUTLINE_WIDTH)
