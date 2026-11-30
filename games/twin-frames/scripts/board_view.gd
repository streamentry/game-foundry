class_name TwinFramesBoard
extends VBoxContainer
## Draws frame A above frame B. Cells are Buttons; main.gd routes taps,
## swipes and keys. Rendering reads state only and never changes it.

const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")

const CELL_SIZE: Vector2 = Vector2(88, 48)
const CELL_FONT: int = 16
const PULSE_SECONDS: float = 0.16
const FRAME_NAMES: Array = ["A", "B"]

var frame_cells: Array = [[], []]
var tap_callback: Callable


func build(on_tap: Callable) -> void:
    tap_callback = on_tap
    add_theme_constant_override("separation", 6)
    for frame in range(2):
        add_child(_frame_panel(frame))


## Paints every cell from state. `matches` is the list of linked cell indices.
## `names_shown` is false at larger text sizes: the tier name is then left out of
## the cell (it stays in the spoken name) so every cell keeps its 88 px width.
func render(state: Dictionary, matches: Array, names_shown: bool = true) -> void:
    for frame in range(2):
        var values: Array = state["a"] if frame == 0 else state["b"]
        for cell in range(Rules.CELLS):
            var linked: bool = matches.has(cell)
            _paint(frame_cells[frame][cell], frame, cell, int(values[cell]), linked, names_shown)


## Small scale pop on every tile that appeared or changed. Visual only.
func pulse_new_tiles(before: Dictionary, after: Dictionary) -> void:
    for frame in range(2):
        var old_values: Array = before["a"] if frame == 0 else before["b"]
        var new_values: Array = after["a"] if frame == 0 else after["b"]
        for cell in range(Rules.CELLS):
            if int(new_values[cell]) > 0 and int(new_values[cell]) != int(old_values[cell]):
                _pulse(frame_cells[frame][cell])


func _frame_panel(frame: int) -> PanelContainer:
    var edge: Color = Palette.FRAME_A if frame == 0 else Palette.FRAME_B
    var panel := PanelContainer.new()
    var frame_style: StyleBoxFlat = Palette.box(Palette.PANEL, edge, 2, 16)
    frame_style.set_content_margin_all(2)
    panel.add_theme_stylebox_override("panel", frame_style)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 4)
    panel.add_child(column)
    var title := Label.new()
    title.text = "FRAME %s" % FRAME_NAMES[frame]
    title.set_meta("base_font", 16)
    title.add_theme_font_size_override("font_size", 16)
    title.add_theme_color_override("font_color", edge)
    title.accessibility_name = "Frame %s" % FRAME_NAMES[frame]
    column.add_child(title)
    var grid := GridContainer.new()
    grid.columns = Rules.SIZE
    grid.add_theme_constant_override("h_separation", 4)
    grid.add_theme_constant_override("v_separation", 4)
    column.add_child(grid)
    var cells: Array = []
    for cell in range(Rules.CELLS):
        var button := Button.new()
        button.custom_minimum_size = CELL_SIZE
        button.focus_mode = Control.FOCUS_ALL
        button.set_meta("base_font", CELL_FONT)
        button.add_theme_font_size_override("font_size", CELL_FONT)
        button.pressed.connect(tap_callback.bind(frame, cell))
        grid.add_child(button)
        cells.append(button)
    frame_cells[frame] = cells
    return panel


func _paint(button: Button, frame: int, cell: int, tier: int, linked: bool, names_shown: bool) -> void:
    var where: String = "Frame %s, row %d, column %d" % [
        FRAME_NAMES[frame], floori(float(cell) / float(Rules.SIZE)) + 1, cell % Rules.SIZE + 1]
    if tier == 0:
        button.text = ""
        button.accessibility_name = "%s, empty" % where
        _apply_tile(button, Palette.SLOT, Palette.PANEL_EDGE, 1, Palette.INK)
        return
    var glyph_line: String = "%s %d" % [Palette.TIER_GLYPHS[tier], tier]
    if names_shown:
        button.text = "%s%s\n%s" % [glyph_line, " LINK" if linked else "", Palette.TIER_NAMES[tier]]
    else:
        button.text = glyph_line + ("\nLINK" if linked else "")
    var link_note: String = ", ready pair with the other frame, tap to expose" if linked else ""
    button.accessibility_name = "%s, %s, tier %d%s" % [where, Palette.TIER_NAMES[tier], tier, link_note]
    var edge: Color = Palette.LINK if linked else Palette.PANEL_EDGE
    var width: int = 4 if linked else 1
    _apply_tile(button, Palette.tier_fill(tier), edge, width, Palette.tier_ink(tier))


func _apply_tile(button: Button, fill: Color, edge: Color, width: int, ink: Color) -> void:
    button.add_theme_stylebox_override("normal", Palette.box(fill, edge, width, 8))
    button.add_theme_stylebox_override("hover", Palette.box(fill.lightened(0.08), edge, width, 8))
    button.add_theme_stylebox_override("pressed", Palette.box(fill.darkened(0.1), edge, width, 8))
    button.add_theme_stylebox_override("disabled", Palette.box(fill, edge, width, 8))
    button.add_theme_stylebox_override("focus", Palette.box(Color(0, 0, 0, 0), Palette.FOCUS, 3, 8))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        button.add_theme_color_override(mode, ink)


func _pulse(button: Button) -> void:
    button.pivot_offset = CELL_SIZE * 0.5
    button.scale = Vector2(0.9, 0.9)
    var tween := button.create_tween()
    tween.tween_property(button, "scale", Vector2.ONE, PULSE_SECONDS) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
