extends Control
## Night skyline (QA A6, P2, P3): a small building facade under the badge line.
## One tower per chapter of ten journey boards, ten windows stacked bottom to top
## (board 1 of a chapter is the bottom window). A solved board's window is lit; the
## current board's window gets a gold frame. Lit windows carry a dark mullion cross, so
## lit and dark differ by shape as well as colour. The panel holds no text and never
## takes input. It only reads `user://milestones.json`; it never writes it.

const Chapters = preload("res://scripts/chapters.gd")

const SHADE := Color("#12030F")      # tower body and mullions
const ACCENT := Color("#F58DB9")     # lit window
const SOFT := Color("#3B1442")       # dark window
const SECONDARY := Color("#FFE3A3")  # current-board frame (gold)
const PATH := "user://milestones.json"
const MIN_HEIGHT := 88
const TOWER_GAP := 4.0
const WINDOW_GUTTER := 2.0
const TOWER_INSET := 3.0
const TOP_STEPS := [0.0, 4.0, 8.0]   # deterministic roofline variation per tower
const MULLION := 1.0
const FRAME := 2.0

var _lit: Array = []
var _current: int = -1


func _init() -> void:
    custom_minimum_size = Vector2(0, MIN_HEIGHT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    focus_mode = Control.FOCUS_NONE


## One bool per board: lit when solved. Solving board i unlocks i + 1, so every board
## below `unlocked - 1` was solved; the milestone keys cover the most recent board.
static func lit_windows(unlocked: int, solved_keys: Array, count: int) -> Array:
    var solved := {}
    for key in solved_keys:
        solved[str(key)] = true
    var lit: Array = []
    for i in range(count):
        lit.append(i < unlocked - 1 or solved.has(str(i)))
    return lit


## Solved board keys from the milestones file, read only. Any missing or invalid file
## gives an empty list.
static func read_solved_keys() -> Array:
    if not FileAccess.file_exists(PATH):
        return []
    var parser := JSON.new()
    if parser.parse(FileAccess.get_file_as_string(PATH)) != OK:
        return []
    var raw: Variant = parser.data
    if typeof(raw) == TYPE_DICTIONARY and raw.get("solved") is Array:
        var solved: Array = raw["solved"]
        return solved.duplicate()
    return []


func set_state(lit: Array, current: int) -> void:
    _lit = lit.duplicate()
    _current = current
    var lit_count := 0
    for flag in _lit:
        if flag:
            lit_count += 1
    accessibility_name = tr("%d of %d windows lit") % [lit_count, _lit.size()]
    queue_redraw()


func _draw() -> void:
    var width := size.x
    var height := size.y
    var towers := Chapters.chapter_count(_lit.size())
    if towers <= 0 or width <= 0.0 or height <= 0.0:
        return
    var tower_width := (width - TOWER_GAP * (towers - 1)) / towers
    if tower_width <= TOWER_INSET * 2.0:
        return
    for tower in range(towers):
        _draw_tower(tower, tower * (tower_width + TOWER_GAP), tower_width, height)


func _draw_tower(tower: int, left: float, tower_width: float, height: float) -> void:
    var top: float = TOP_STEPS[tower % TOP_STEPS.size()]
    draw_rect(Rect2(left, top, tower_width, height - top), SHADE)
    # Two windows per floor, five floors: windows stay close to square on a phone.
    var per_tower := Chapters.SIZE
    var columns := 2
    var floors := int(ceil(float(per_tower) / columns))
    var pitch_x := (tower_width - TOWER_INSET * 2.0) / columns
    var pitch_y := (height - top - TOWER_INSET * 2.0) / floors
    var side := minf(pitch_x, pitch_y) - WINDOW_GUTTER
    var span := pitch_x * columns
    var start_x := left + (tower_width - span) / 2.0
    for slot in range(per_tower):
        var index := tower * per_tower + slot
        if index >= _lit.size():
            break
        var row := int(slot / columns)
        var col := slot % columns
        var cx := start_x + pitch_x * (col + 0.5)
        var cy := height - TOWER_INSET - pitch_y * (row + 0.5)
        var window := Rect2(cx - side / 2.0, cy - side / 2.0, side, side)
        if bool(_lit[index]):
            draw_rect(window, ACCENT)
            var mid_x := window.position.x + window.size.x / 2.0
            var mid_y := window.position.y + window.size.y / 2.0
            draw_line(Vector2(mid_x, window.position.y), Vector2(mid_x, window.end.y), SHADE, MULLION)
            draw_line(Vector2(window.position.x, mid_y), Vector2(window.end.x, mid_y), SHADE, MULLION)
        else:
            draw_rect(window, SOFT)
        if index == _current:
            draw_rect(window.grow(FRAME / 2.0), SECONDARY, false, FRAME)
