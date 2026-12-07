extends Panel
## The Atlas: every journey board grouped by chapter. Unlocked boards open directly;
## locked boards are shown but disabled. A mapped board (solved, or recorded in the
## milestones file) carries a small drawn gold star. Hidden until open() is called.
const Chapters = preload("res://scripts/chapters.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SafeArea = preload("res://scripts/safe_area.gd")

signal board_chosen(index: int)
signal closed

const PANEL_BG := Color("#0E1638")
const SURFACE_ALT := Color("#26366B")
const SURFACE_HOVER := Color("#30437F")
const PRESSED := Color("#16214A")
const INK := Color("#F4F1E6")
const INK_MUTED := Color("#B9C2E0")
const ACCENT := Color("#F5D27A")
const FOCUS := Color("#9CC3FF")
const BOARD_PX: int = 56
const GRID_GAP: int = 8
const COLUMNS: int = 5
const SIDE_MARGIN: int = 18
const CLOSE_HEIGHT: int = 54

## One button per journey board, in board order: board_buttons[i] is board i.
var board_buttons: Array = []
var close_button: Button
var _content: VBoxContainer


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_theme_stylebox_override("panel", _box(PANEL_BG, 0))
    visible = false
    # The inset keeps the content out of the notch and home-indicator areas; the
    # panel background stays full-bleed behind it.
    var inset := Control.new()
    inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(inset)
    SafeArea.attach(inset)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for item in [["margin_left", SIDE_MARGIN], ["margin_right", SIDE_MARGIN], ["margin_top", 24], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(item[0], item[1])
    inset.add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)
    column.add_child(_top_bar())
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(scroll)
    _content = VBoxContainer.new()
    _content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _content.add_theme_constant_override("separation", 20)
    scroll.add_child(_content)


## Shows the Atlas. `unlocked` is the number of boards the player may open, `current`
## the zero-based board on screen (focused when it can be opened).
func open(unlocked: int, current: int) -> void:
    _rebuild(unlocked, current)
    visible = true
    var target: Button = board_buttons[clampi(current, 0, board_buttons.size() - 1)]
    if target.disabled:
        close_button.grab_focus()
    else:
        target.grab_focus()


func close() -> void:
    visible = false
    closed.emit()


func _top_bar() -> HBoxContainer:
    var bar := HBoxContainer.new()
    bar.add_theme_constant_override("separation", 8)
    var kicker := Label.new()
    kicker.text = tr("THE ATLAS")
    kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    kicker.add_theme_font_size_override("font_size", 16)
    kicker.add_theme_color_override("font_color", ACCENT)
    bar.add_child(kicker)
    close_button = Button.new()
    close_button.text = tr("Close")
    close_button.accessibility_name = tr("Close")
    close_button.custom_minimum_size = Vector2(120, CLOSE_HEIGHT)
    close_button.add_theme_font_size_override("font_size", 16)
    _style_button(close_button, SURFACE_ALT)
    close_button.pressed.connect(close)
    bar.add_child(close_button)
    return bar


func _rebuild(unlocked: int, current: int) -> void:
    for old in _content.get_children():
        _content.remove_child(old)
        old.queue_free()
    board_buttons.clear()
    Milestones._load()
    var count: int = Factory.COUNT
    for chapter in range(int(ceil(float(count) / Chapters.SIZE))):
        var first: int = chapter * Chapters.SIZE
        var last: int = mini(first + Chapters.SIZE, count)
        var mapped: int = 0
        for index in range(first, last):
            if _is_mapped(index, unlocked):
                mapped += 1
        var block := VBoxContainer.new()
        block.add_theme_constant_override("separation", 8)
        _content.add_child(block)
        block.add_child(_label(tr("Chapter %d · %s") % [chapter + 1, tr(Chapters.NAMES[chapter])], INK))
        block.add_child(_label(tr("%d of %d mapped") % [mapped, last - first], INK_MUTED))
        var grid := GridContainer.new()
        grid.columns = COLUMNS
        grid.add_theme_constant_override("h_separation", GRID_GAP)
        grid.add_theme_constant_override("v_separation", GRID_GAP)
        block.add_child(grid)
        for index in range(first, last):
            var button := _board_button(index, unlocked, current)
            grid.add_child(button)
            board_buttons.append(button)


func _board_button(index: int, unlocked: int, current: int) -> Button:
    var number: int = index + 1
    var mapped: bool = _is_mapped(index, unlocked)
    var button := Button.new()
    button.text = str(number)
    button.custom_minimum_size = Vector2(BOARD_PX, BOARD_PX)
    button.add_theme_font_size_override("font_size", 16)
    button.disabled = index >= unlocked
    if button.disabled:
        button.accessibility_name = tr("Round %d, locked") % number
    elif mapped:
        button.accessibility_name = tr("Round %d, mapped") % number
    else:
        button.accessibility_name = tr("Round %d") % number
    _style_board(button, index == current)
    if mapped:
        button.add_child(_star_mark())
    button.pressed.connect(_choose.bind(index))
    return button


func _choose(index: int) -> void:
    board_chosen.emit(index)


## Gold star in the top-right corner of a mapped board; the number stays readable.
func _star_mark() -> Control:
    var star := Control.new()
    star.mouse_filter = Control.MOUSE_FILTER_IGNORE
    star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    star.offset_left = -18.0
    star.offset_right = -4.0
    star.offset_top = 4.0
    star.offset_bottom = 18.0
    star.draw.connect(_draw_star.bind(star))
    return star


func _draw_star(star: Control) -> void:
    var center: Vector2 = star.size / 2.0
    var outer: float = minf(star.size.x, star.size.y) / 2.0
    var inner: float = outer * 0.42
    var points := PackedVector2Array()
    for i in range(10):
        var radius: float = outer if i % 2 == 0 else inner
        var angle: float = -PI / 2.0 + i * PI / 5.0
        points.append(center + Vector2(cos(angle), sin(angle)) * radius)
    star.draw_colored_polygon(points, ACCENT)


## A board counts as mapped once the player is past it, or when it was solved.
func _is_mapped(index: int, unlocked: int) -> bool:
    return index + 1 < unlocked or Milestones._solved.has(str(index))


func _style_board(button: Button, is_current: bool) -> void:
    var edge: Color = ACCENT if is_current else Color(0, 0, 0, 0)
    var edge_width: int = 3 if is_current else 0
    button.add_theme_stylebox_override("normal", _box(SURFACE_ALT, 12, edge, edge_width))
    button.add_theme_stylebox_override("hover", _box(SURFACE_HOVER, 12, edge, edge_width))
    button.add_theme_stylebox_override("pressed", _box(PRESSED, 12, edge, edge_width))
    button.add_theme_stylebox_override("disabled", _box(Color(SURFACE_ALT, 0.4), 12, edge, edge_width))
    button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), 12, FOCUS, 3))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(mode, INK)
    button.add_theme_color_override("font_disabled_color", Color(INK, 0.45))


func _style_button(button: Button, fill: Color) -> void:
    button.add_theme_stylebox_override("normal", _box(fill, 12))
    button.add_theme_stylebox_override("hover", _box(SURFACE_HOVER, 12))
    button.add_theme_stylebox_override("pressed", _box(PRESSED, 12))
    button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), 12, FOCUS, 3))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(mode, INK)


func _label(message: String, color: Color) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", 16)
    item.add_theme_color_override("font_color", color)
    return item


static func _box(fill: Color, radius: int, border: Color = Color(0, 0, 0, 0), width: int = 0) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.set_corner_radius_all(radius)
    if width > 0:
        box.border_color = border
        box.set_border_width_all(width)
    return box
