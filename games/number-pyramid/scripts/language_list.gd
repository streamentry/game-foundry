extends ColorRect
## The list of languages, each in its own words. One tap picks a language; the host switches the
## whole game at once. The host is never called from here: the list only emits signals.

const Look = preload("res://scripts/look.gd")
const I18n = preload("res://scripts/i18n.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const BACK_ICON = preload("res://assets/art/tool-back.svg")

signal closed
signal picked(code: String)

var buttons: Dictionary = {}
var _scroll: ScrollContainer
var _column: VBoxContainer


static func attach(host: Control) -> Control:
	var list: Control = load("res://scripts/language_list.gd").new()
	host.add_child(list)
	return list


func _ready() -> void:
	color = Look.SHEET
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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


## The names need fonts for every script, so the list is rebuilt each time it opens.
func open(chosen: String) -> void:
	_rebuild(chosen)
	visible = true
	var current: Button = buttons.get(chosen, buttons[""])
	current.grab_focus(true)
	await get_tree().process_frame
	if is_instance_valid(current) and is_inside_tree():
		_scroll.ensure_control_visible(current)


func close() -> void:
	visible = false
	closed.emit()


func _rebuild(chosen: String) -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	buttons.clear()
	_column.add_child(_header())
	_add("", Look.t("Device language"), chosen)
	for entry in I18n.offered():
		_add(entry[0], entry[1], chosen)


func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(Look.round_button("", BACK_ICON, "Back", close))
	var heading := Look.title(Look.t("Language"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(heading)
	return row


## The language in use is filled and carries a dot, so it is not told by colour alone.
func _add(code: String, caption: String, chosen: String) -> void:
	var on: bool = code == chosen
	var button: Button = Look.button(caption, _pick.bind(code), "primary" if on else "quiet")
	if code != "":
		# A language's own name must not be translated into the current language.
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.accessibility_name = caption
	if on:
		button.text = "•  " + caption
		button.accessibility_description = Look.t("Selected")
	buttons[code] = button
	_column.add_child(button)


func _pick(code: String) -> void:
	picked.emit(code)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
