extends ColorRect
## The list of languages, each in its own words. One tap switches the whole game at once.

const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const I18n = preload("res://scripts/i18n.gd")
const PAPER = Color("#F7F7EF")

var buttons: Dictionary = {}
var _host: Control
var _scroll: ScrollContainer
var _column: VBoxContainer


static func attach(host: Control) -> Node:
    var list = load("res://scripts/language_list.gd").new()
    list._host = host
    host.add_child(list)
    return list


func _ready() -> void:
    color = PAPER
    mouse_filter = Control.MOUSE_FILTER_STOP
    visible = false
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _scroll = ScrollContainer.new()
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(_scroll)
    _scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(_scroll)
    TouchScroll.attach(_scroll)
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
        margin.add_theme_constant_override(side, 18)
    _scroll.add_child(margin)
    _column = VBoxContainer.new()
    _column.add_theme_constant_override("separation", 8)
    margin.add_child(_column)


## The names need fonts for every script, so the list is built only when it is opened.
func open(chosen: String) -> void:
    if buttons.is_empty():
        _column.add_child(_host._label("Language", 27))
        _column.add_child(_host._button("Close", close, "outline"))
        _add("", "Device language", chosen)
        for entry in I18n.offered():
            _add(entry[0], entry[1], chosen)
    visible = true
    _host.journey_view.visible = false
    var current: Button = buttons.get(chosen, buttons[""])
    current.grab_focus()
    await get_tree().process_frame
    if is_instance_valid(current) and is_inside_tree():
        _scroll.ensure_control_visible(current)


## The language in use is filled and carries a dot, so it is not told by colour alone.
func _add(code: String, caption: String, chosen: String) -> void:
    var on: bool = code == chosen
    var button: Button = _host._button(caption, _host.set_language.bind(code), "primary" if on else "quiet")
    if code != "":
        button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
        button.accessibility_name = caption
    if on:
        button.text = "•  " + tr(caption)
        button.accessibility_description = tr("Selected")
    buttons[code] = button
    _column.add_child(button)


func close() -> void:
    visible = false
    _host.journey_view.visible = true
    _host.language_button.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
    if visible and event.is_action_pressed(&"ui_cancel"):
        close()
        get_viewport().set_input_as_handled()
