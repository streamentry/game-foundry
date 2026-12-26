extends Control
## The quarry map: the journey boards and the big pyramids, each chapter drawn as a pyramid of stones.
## Solved stones are gold, the board you are on has a blue ring, and locked stones are faded and
## cannot be pressed. Each section is built the first time it is shown, then reused.

const Look = preload("res://scripts/look.gd")
const Chapters = preload("res://scripts/chapters.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const Factory = preload("res://scripts/level_factory.gd")

signal closed
## Indexes are 0-based: journey_picked(0) is board 1.
signal journey_picked(index: int)
signal big_picked(board: int)
signal daily_picked

const BIG_COUNT := 60
const BIG_PER_PANEL := 15
const BIG_PANELS := 4
const JOURNEY_BASE := 4
const BIG_BASE := 5
const JOURNEY_STONE := Vector2(64, 50)
const BIG_STONE := Vector2(58, 48)
const STONE_PX := 18
const BACK_ICON := preload("res://assets/art/tool-back.svg")
## Spoken names by state, in this order: solved, open now (the board you are on), open, locked.
const JOURNEY_NAMES := ["Board %d, solved", "Board %d, open now", "Board %d, open", "Board %d, locked"]
const BIG_NAMES := ["Big pyramid %d, solved", "Big pyramid %d, open now", "Big pyramid %d, open", "Big pyramid %d, locked"]

## "journey" or "big": the section on screen.
var section := "journey"
var level := 0
var unlocked := 1
var solved_top := false
var in_daily := false
var daily_text := ""
var big_solved: Array = []
var big_board := -1
var buttons_journey: Dictionary = {}
var buttons_big: Dictionary = {}
var tab_journey: Button
var tab_big: Button
var today_button: Button
var daily_label: Label
var scroll: ScrollContainer
var journey_box: VBoxContainer
var big_box: VBoxContainer
## Each entry is [node, Callable returning the text]; refreshed on open and on language change.
var _texts: Array = []
var _journey_built := false
var _big_built := false


## Adds a full-screen map to `host`, hidden until open() is called.
static func attach(host: Control) -> Control:
    var map: Control = load("res://scripts/quarry_map.gd").new()
    map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.add_child(map)
    return map


## Stone indexes per row, top row first, for a pyramid whose bottom row holds `base` stones.
static func rows(base: int) -> Array:
    var bottom_up: Array = []
    var start := 0
    for length in range(base, 0, -1):
        var row: Array = []
        for k in range(length):
            row.append(start + k)
        bottom_up.append(row)
        start += length
    bottom_up.reverse()
    return bottom_up


static func _panel_style(panel: PanelContainer) -> void:
    var shape := StyleBoxFlat.new()
    shape.bg_color = Look.SHEET
    shape.set_corner_radius_all(20)
    shape.set_content_margin_all(14)
    panel.add_theme_stylebox_override("panel", shape)


func _ready() -> void:
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    var backdrop := ColorRect.new()
    backdrop.color = Look.SKY
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(backdrop)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll = ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    TouchScroll.attach(scroll)
    var margin := MarginContainer.new()
    for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 16], ["margin_bottom", 32]]:
        margin.add_theme_constant_override(kv[0], kv[1])
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(margin)
    var page := VBoxContainer.new()
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation", 12)
    margin.add_child(page)
    _build_header(page)
    _build_tabs(page)
    journey_box = VBoxContainer.new()
    big_box = VBoxContainer.new()
    for box in [journey_box, big_box]:
        box.add_theme_constant_override("separation", 14)
        box.visible = false
        page.add_child(box)


func open(info: Dictionary) -> void:
    level = int(info.get("level", 0))
    unlocked = int(info.get("unlocked", 1))
    solved_top = bool(info.get("solved_top", false))
    in_daily = bool(info.get("in_daily", false))
    daily_text = str(info.get("daily_text", ""))
    var solved: Array = info.get("big_solved", [])
    big_solved = solved.duplicate()
    big_board = int(info.get("big_board", -1))
    visible = true
    _show_section(str(info.get("section", "journey")), true)


func close() -> void:
    if not visible:
        return
    visible = false
    release_focus()
    closed.emit()


func retranslate() -> void:
    _refresh()


func restyle() -> void:
    Look.style(today_button, "primary")
    for box in [journey_box, big_box]:
        for child in box.get_children():
            if child is PanelContainer:
                _panel_style(child)
    _refresh()


func _unhandled_input(event: InputEvent) -> void:
    if visible and event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        close()


func _build_header(page: VBoxContainer) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    page.add_child(row)
    row.add_child(Look.round_button("", BACK_ICON, "Back", close))
    var heading := Look.title("", 24)
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _text(row, heading, _title_text)
    today_button = Look.button("", _on_today, "primary")
    page.add_child(today_button)
    _track(today_button, _today_text)
    daily_label = Look.label("", 16)
    page.add_child(daily_label)


func _build_tabs(page: VBoxContainer) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    page.add_child(row)
    tab_journey = Look.button("", _on_tab.bind("journey"), "tool")
    tab_big = Look.button("", _on_tab.bind("big"), "tool")
    row.add_child(tab_journey)
    row.add_child(tab_big)


func _show_section(which: String, reveal: bool) -> void:
    section = "big" if which == "big" else "journey"
    if section == "big" and not _big_built:
        _build_big()
    if section == "journey" and not _journey_built:
        _build_journey()
    journey_box.visible = section == "journey"
    big_box.visible = section == "big"
    scroll.scroll_vertical = 0
    _refresh()
    if reveal:
        _reveal_current()


## Chapters of ten journey boards: the bottom row holds boards 1 to 4, the top stone is board 10.
func _build_journey() -> void:
    _journey_built = true
    for chapter in range(Chapters.chapter_count(Factory.COUNT)):
        var first := chapter * Chapters.SIZE
        var column := _panel(journey_box)
        _text(column, Look.title("", 20), _chapter_name.bind(first))
        _text(column, Look.label("", 16), _journey_count.bind(first))
        _pyramid(column, JOURNEY_BASE, first, JOURNEY_STONE, true)


## Panels of 15 big pyramids, each drawn with five stones along the bottom.
func _build_big() -> void:
    _big_built = true
    _text(big_box, Look.label("", 16), _big_intro_text)
    for panel in range(BIG_PANELS):
        var first := panel * BIG_PER_PANEL
        var column := _panel(big_box)
        _text(column, Look.title("", 20), _big_title.bind(first))
        _text(column, Look.label("", 16), _big_count.bind(first))
        _text(column, Look.label("", 16), _big_width.bind(first))
        _pyramid(column, BIG_BASE, first, BIG_STONE, false)


func _panel(parent: Control) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _panel_style(panel)
    parent.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    panel.add_child(column)
    return column


func _pyramid(column: VBoxContainer, base: int, first: int, size: Vector2, journey: bool) -> void:
    var pyramid := VBoxContainer.new()
    pyramid.alignment = BoxContainer.ALIGNMENT_CENTER
    pyramid.layout_direction = Control.LAYOUT_DIRECTION_LTR
    pyramid.add_theme_constant_override("separation", 0)
    column.add_child(pyramid)
    for row in rows(base):
        var line := HBoxContainer.new()
        line.alignment = BoxContainer.ALIGNMENT_CENTER
        line.add_theme_constant_override("separation", 0)
        pyramid.add_child(line)
        for k in row:
            line.add_child(_stone(first + k, journey, size))


func _stone(index: int, journey: bool, size: Vector2) -> Button:
    var item: Button
    if journey:
        item = Look.stone(size, STONE_PX, _on_journey.bind(index))
        buttons_journey[index] = item
    else:
        item = Look.stone(size, STONE_PX, _on_big.bind(index))
        buttons_big[index] = item
    return item


func _refresh() -> void:
    for entry in _texts:
        _set_text(entry[0], entry[1].call())
    daily_label.text = daily_text
    _style_tabs()
    if section == "journey":
        for index in buttons_journey:
            _dress_journey(index)
    else:
        for index in buttons_big:
            _dress_big(index)


func _style_tabs() -> void:
    var on_journey := section == "journey"
    _tab(tab_journey, Look.t("Journey"), on_journey)
    _tab(tab_big, Look.t("Big pyramids"), not on_journey)


func _tab(item: Button, words: String, on: bool) -> void:
    item.text = words
    Look.tick(item, on, Look.ACCENT_INK)
    item.accessibility_name = words
    item.accessibility_description = Look.t("Selected") if on else ""
    Look.style(item, "primary" if on else "tool")
    if on:   # the tick stands beside the words, not at the edge
        for mode in ["normal", "hover", "pressed"]:
            item.get_theme_stylebox(mode).content_margin_left = 16


func _dress_journey(index: int) -> void:
    _dress_stone(buttons_journey[index], index + 1, _journey_solved(index), index < unlocked, index == level, JOURNEY_NAMES)


func _dress_big(index: int) -> void:
    _dress_stone(buttons_big[index], index + 1, big_solved.has(index), true, index == big_board, BIG_NAMES)


## Solved: gold with a carved line and a check mark. Locked: faded and disabled. Current: blue ring.
func _dress_stone(item: Button, number: int, done: bool, open: bool, current: bool, words: Array) -> void:
    item.text = str(number)
    Look.tick(item, done)
    item.disabled = not open
    Look.dress(item, "gold" if done else "plain", not open, current, false, done)
    var word := 0 if done else (3 if not open else (1 if current else 2))
    item.accessibility_name = Look.t(words[word]) % number


func _journey_solved(index: int) -> bool:
    return unlocked > index + 1 or (index == Factory.COUNT - 1 and solved_top)


func _journey_done(first: int) -> int:
    var done := 0
    for index in range(first, first + Chapters.SIZE):
        if _journey_solved(index):
            done += 1
    return done


func _big_done(first: int) -> int:
    var done := 0
    for index in range(first, first + BIG_PER_PANEL):
        if big_solved.has(index):
            done += 1
    return done


func _reveal_current() -> void:
    var item: Variant = buttons_journey.get(level) if section == "journey" else buttons_big.get(big_board)
    if not (item is Button) or (item as Button).disabled:
        return
    var stone := item as Button
    stone.grab_focus(true)
    _scroll_to(stone)
    await get_tree().process_frame
    await get_tree().process_frame
    if is_instance_valid(stone) and is_visible_in_tree():
        _scroll_to(stone)   # wrapped lines take their height a frame later


## Brings the stone to the middle of the screen.
func _scroll_to(stone: Button) -> void:
    if stone.is_inside_tree():
        var middle := stone.get_global_rect().get_center().y - scroll.get_global_rect().get_center().y
        scroll.scroll_vertical += int(middle)


func _on_journey(index: int) -> void:
    journey_picked.emit(index)


func _on_big(board: int) -> void:
    big_picked.emit(board)


func _on_today() -> void:
    daily_picked.emit()


func _on_tab(which: String) -> void:
    _show_section(which, false)


func _text(parent: Control, item: Control, value: Callable) -> void:
    parent.add_child(item)
    _track(item, value)


func _track(item: Control, value: Callable) -> void:
    _texts.append([item, value])
    _set_text(item, value.call())


func _set_text(item: Control, value: String) -> void:
    item.set(&"text", value)
    item.accessibility_name = value


func _title_text() -> String:
    return Look.t("Quarry map")


func _today_text() -> String:
    return Look.t("Today's board")


func _chapter_name(first: int) -> String:
    return Chapters.name_of(first)


func _journey_count(first: int) -> String:
    return Look.t("%d of %d solved") % [_journey_done(first), Chapters.SIZE]


func _big_title(first: int) -> String:
    return Look.t("Big pyramids %d to %d") % [first + 1, first + BIG_PER_PANEL]


func _big_count(first: int) -> String:
    return Look.t("%d of %d solved") % [_big_done(first), BIG_PER_PANEL]


func _big_width(first: int) -> String:
    return Look.t("Five stones wide") if first < 30 else Look.t("Six stones wide")


func _big_intro_text() -> String:
    return Look.t("Five or six stones along the bottom, and you write on every one. Play them in any order.")
