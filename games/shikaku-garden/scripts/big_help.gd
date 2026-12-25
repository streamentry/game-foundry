extends ColorRect
## The "?" sheet of the big gardens: three small pictures of real boards, a key to every mark,
## and the reason behind the last hint. One tap closes it.

signal closed

const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const Board = preload("res://scripts/big_board.gd")
const PAPER = Color("#F7F7EF")
const INK = Color("#293C36")
const GREEN = Color("#277A65")
const PICTURE_CELL: float = 40.0
const LAWN_ONLY: Dictionary = {"rows": 2, "cols": 4, "clues": [[1, 1, 6], [1, 3, 2]]}

## The last hint, in full. Set by big_gardens.gd.
var why: String = ""
var _why_title: Label
var _why_text: Label
var _close: Button


## big = false is the journey's sheet: the "Gentle" line only describes the big gardens' levels.
func build(host: Control, big: bool = true) -> void:
    color = PAPER
    mouse_filter = Control.MOUSE_FILTER_STOP
    visible = false
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    TouchScroll.attach(scroll)
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
        margin.add_theme_constant_override(side, 18)
    scroll.add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    margin.add_child(column)
    column.add_child(host._label("How to play", 27, INK))
    var steps: Array = [
        ["Drag from corner to corner. The badge counts the squares.", [], "drag"],
        ["Each rectangle holds one number and covers that many squares.", [[0, 0, 2, 3]], ""],
        ["Fill the whole garden and it flowers.", [[0, 0, 2, 3], [0, 3, 2, 1]], "bloom"],
    ]
    for step in steps:
        column.add_child(host._label(step[0], 18, INK))
        column.add_child(_picture(step[1], step[2]))
    column.add_child(host._label("Good to know", 18, GREEN))
    for line in ["Tap a rectangle to lift it. Lay a new one over it to replace it.",
            "You can also tap two opposite corners.",
            "A circled number and yellow squares show what a hint is about.",
            "Every garden has one answer, and you never have to guess.",
            "Gentle looks at one number at a time. Steady asks which number can reach a square. Deep asks which squares a number must take."]:
        if not big and line.begins_with("Gentle looks at one number at a time."):
            continue
        column.add_child(host._label(line, 16, INK))
    _why_title = host._label("Why the last hint works", 18, GREEN)
    _why_text = host._label("", 16, INK)
    column.add_child(_why_title)
    column.add_child(_why_text)
    _close = host._button("Close", close, "primary")
    column.add_child(_close)


func _picture(beds: Array, kind: String) -> Control:
    var picture := Board.new()
    picture.focus_mode = Control.FOCUS_NONE
    picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
    picture.locked = true
    picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    picture.show_garden(LAWN_ONLY, beds, PICTURE_CELL)
    if kind == "drag":
        picture.show_drag(Vector2i(0, 0), Vector2i(2, 1))
    elif kind == "bloom":
        picture.bloom = 1.0
    return picture


func open() -> void:
    _why_title.visible = why != ""
    _why_text.visible = why != ""
    _why_text.text = why
    visible = true
    _close.grab_focus()


func close() -> void:
    visible = false
    closed.emit()
