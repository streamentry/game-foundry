extends Control
## Dust & Gold screen. Builds its UI in code; all game rules live in dust_rules.gd.

const Rules = preload("res://scripts/dust_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Palettes = preload("res://scripts/palettes.gd")
const BoardView = preload("res://scripts/board_view.gd")

const TITLE_SIZE: int = 34
const FONT_SIZE: int = 22
const TOUCH_MIN: float = 56.0
const GUTTER: int = 16
const BOARD_PIXELS: float = 340.0
const PACE_NAMES: Array = ["Slow", "Normal"]
const PACE_SPEEDS: Array = [1.2, 3.0]
const KIND_NAMES: Array = ["Stone", "Reed", "Pool"]
const INK: Color = Color("#2B2620")
const PAPER: Color = Color("#F6F1E4")
const BUTTON_FILL: Color = Color("#FFFDF7")
const BUTTON_PRESSED: Color = Color("#E8DDC5")
const FOCUS_RING: Color = Color("#8A6A1F")
const INTRO: String = "Place tiles on the garden. Every turn, every tile ages. Aged tiles fade to grey dust, and dust blocks its square. Sweep clears the whole garden and banks points."
const START_TEXT: String = "Choose a tile, then tap an empty square."
const LOCKED_TEXT: String = "The garden is locked. Sweep it to begin again."

var progress: Dictionary = {}
var state: Dictionary = {}
var kind_selected: int = Rules.STONE
var pace_index: int = 0
var palette_index: int = 0
var sweep_armed: bool = false
var fades: Array = []
var board: BoardView
var kind_buttons: Array[Button] = []
var sweep_button: Button
var pace_button: Button
var palette_button: Button
var restart_button: Button
var status_label: Label
var stats_label: Label


func _ready() -> void:
    progress = Progress.load_saved()
    state = progress["board"]
    palette_index = _clamped_palette(int(progress["palette"]))
    for _index in range(Rules.CELL_COUNT):
        fades.append(0.0)
    _build_ui()
    _sync_view()
    _say(LOCKED_TEXT if Rules.is_locked(state) else START_TEXT)


func _process(delta: float) -> void:
    var speed: float = float(PACE_SPEEDS[pace_index])
    var cells: Array = state["cells"]
    var moved: bool = false
    for index in range(Rules.CELL_COUNT):
        var before: float = fades[index]
        fades[index] = Rules.fade_towards(before, Rules.fade_target(cells[index]), delta, speed)
        moved = moved or absf(float(fades[index]) - before) > 0.001
    if moved:
        board.queue_redraw()


func _build_ui() -> void:
    var backdrop := ColorRect.new()
    backdrop.color = PAPER
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)

    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, GUTTER)
    add_child(margin)

    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    margin.add_child(scroll)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 10)
    scroll.add_child(column)

    column.add_child(_label("Dust & Gold", TITLE_SIZE))
    column.add_child(_wrapped(INTRO))
    stats_label = _wrapped("")
    column.add_child(stats_label)

    board = BoardView.new()
    board.custom_minimum_size = Vector2(BOARD_PIXELS, BOARD_PIXELS)
    board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    board.cell_pressed.connect(_place_at)
    column.add_child(board)

    column.add_child(_kind_row())
    status_label = _wrapped("")
    column.add_child(status_label)
    column.add_child(_action_grid())


func _kind_row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    for index in range(KIND_NAMES.size()):
        var button := _button("")
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_select_kind.bind(index + 1))
        kind_buttons.append(button)
        row.add_child(button)
    return row


func _action_grid() -> GridContainer:
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    sweep_button = _button("")
    sweep_button.pressed.connect(_on_sweep_pressed)
    pace_button = _button("")
    pace_button.pressed.connect(_on_pace_pressed)
    palette_button = _button("")
    palette_button.pressed.connect(_on_palette_pressed)
    restart_button = _button("Restart garden")
    restart_button.pressed.connect(_on_restart_pressed)
    for button in [sweep_button, pace_button, palette_button, restart_button]:
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_child(button)
    return grid


func _label(text: String, font_size: int) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", INK)
    return label


func _wrapped(text: String) -> Label:
    var label := _label(text, FONT_SIZE)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return label


func _button(text: String) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = Vector2(0.0, TOUCH_MIN)
    button.add_theme_font_size_override("font_size", FONT_SIZE)
    for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(colour_name, INK)
    button.add_theme_stylebox_override("normal", _box(BUTTON_FILL, INK, 2))
    button.add_theme_stylebox_override("hover", _box(BUTTON_FILL, INK, 2))
    button.add_theme_stylebox_override("pressed", _box(BUTTON_PRESSED, INK, 2))
    button.add_theme_stylebox_override("focus", _box(BUTTON_FILL, FOCUS_RING, 4))
    return button


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = border
    box.set_border_width_all(width)
    box.set_corner_radius_all(10)
    box.content_margin_left = 12.0
    box.content_margin_right = 12.0
    return box


func _sync_view() -> void:
    var colours: Dictionary = Palettes.get_set(palette_index)
    board.set_garden(state["cells"], fades, colours)
    stats_label.text = "Beauty now %d    Peak %d    Banked %d\nDust %d of %d locks the garden" % [
        Rules.beauty(state), int(state["peak"]), int(progress["total_banked"]),
        Rules.dust_count(state), Rules.LOCK_DUST,
    ]
    for index in range(kind_buttons.size()):
        var mark: String = "[x] " if index + 1 == kind_selected else "[ ] "
        kind_buttons[index].text = mark + KIND_NAMES[index]
    sweep_button.text = "Tap again to sweep" if sweep_armed else "Sweep garden"
    pace_button.text = "Pace: " + PACE_NAMES[pace_index]
    palette_button.text = "Palette: " + Palettes.get_set(palette_index)["name"]


func _say(text: String) -> void:
    status_label.text = text


func _clamped_palette(index: int) -> int:
    var available: int = Rules.unlocked_palettes(int(progress["total_banked"])).size()
    return clampi(index, 0, available - 1)


func _commit(message: String) -> void:
    progress["board"] = state
    var saved: bool = Progress.save(progress)
    _sync_view()
    _say(message if saved else "Could not save on this device. Play continues, but progress may not be kept.")


func _select_kind(kind: int) -> void:
    kind_selected = kind
    sweep_armed = false
    _sync_view()


func _place_at(index: int) -> void:
    sweep_armed = false
    var result: Dictionary = Rules.place(state, index, kind_selected)
    if not bool(result["ok"]):
        _sync_view()
        _say(String(result["reason"]))
        return
    state = result["state"]
    _commit("Placed. Every tile has aged one turn." if not Rules.is_locked(state) else LOCKED_TEXT)


func _on_sweep_pressed() -> void:
    if not sweep_armed:
        sweep_armed = true
        _sync_view()
        _say("Sweep clears every tile and all dust. Tap Tap again to sweep, or choose a square to cancel.")
        return
    sweep_armed = false
    var result: Dictionary = Rules.sweep(state)
    if not bool(result["ok"]):
        _sync_view()
        _say(String(result["reason"]))
        return
    var before: int = Rules.unlocked_palettes(int(progress["total_banked"])).size()
    Progress.record_sweep(progress, int(result["banked"]), result["state"])
    state = progress["board"]
    var after: Array = Rules.unlocked_palettes(int(progress["total_banked"]))
    var banked: int = int(result["banked"])
    var message: String = "Swept. Nothing was banked." if banked == 0 else "Swept. Banked %d." % banked
    if after.size() > before:
        message += " New palette unlocked: %s." % String(after[after.size() - 1])
    _commit(message)


func _on_pace_pressed() -> void:
    pace_index = (pace_index + 1) % PACE_NAMES.size()
    _sync_view()


func _on_palette_pressed() -> void:
    var available: int = Rules.unlocked_palettes(int(progress["total_banked"])).size()
    palette_index = (palette_index + 1) % available
    progress["palette"] = palette_index
    _commit("Palette changed to %s." % Palettes.get_set(palette_index)["name"])


func _on_restart_pressed() -> void:
    sweep_armed = false
    state = Rules.new_board(int(state["seed"]))
    _commit("Garden restarted. Nothing was banked.")
