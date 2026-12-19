extends VBoxContainer
## Settings: text size, pace and reduce motion. Emits the choice; main.gd saves it.

const Copy = preload("res://scripts/copy.gd")
const Progress = preload("res://scripts/progress.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

signal text_scale_chosen(percent: int)
signal pace_chosen(pace: String)
signal motion_chosen(on: bool)
signal haptics_chosen(on: bool)

var scale_row: HFlowContainer
var pace_row: HFlowContainer
var motion_button: Button
var haptics_button: Button
var scale_buttons: Dictionary = {}
var pace_buttons: Dictionary = {}
var scale_caption: Label
var pace_caption: Label


func _init() -> void:
	add_theme_constant_override("separation", 12)
	var heading := Label.new()
	heading.theme_type_variation = &"TitleLabel"
	heading.text = Copy.SETTINGS_TITLE
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(heading)
	scale_caption = _caption(Copy.SETTINGS_TEXT)
	add_child(scale_caption)
	scale_row = _row()
	for percent in Progress.TEXT_SCALES:
		var button := _choice_button("%d%%" % percent, _on_scale.bind(percent))
		button.toggle_mode = true
		scale_buttons[percent] = button
		scale_row.add_child(button)
	add_child(scale_row)
	pace_caption = _caption(Copy.SETTINGS_PACE)
	add_child(pace_caption)
	pace_row = _row()
	for pace in Progress.PACES:
		var label: String = Copy.PACE_NORMAL if pace == "normal" else Copy.PACE_SLOW
		var button := _choice_button(label, _on_pace.bind(pace))
		button.toggle_mode = true
		pace_buttons[pace] = button
		pace_row.add_child(button)
	add_child(pace_row)
	motion_button = _choice_button("", _on_motion)
	motion_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(motion_button)
	haptics_button = _choice_button("", _on_haptics)
	haptics_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(haptics_button)
	# A CheckButton: the buttons above show On or Off only through the text refresh() writes.
	var share := Telemetry.switch_in(self)
	if share != null:
		share.custom_minimum_size = Vector2(0.0, 56.0)
	add_child(_caption(Copy.SETTINGS_NOTE))
	add_child(_caption(Copy.VIBRATION_NOTE))
	add_child(_caption(Copy.NO_SOUND_NOTE))


func refresh(progress: Dictionary) -> void:
	for percent in scale_buttons:
		scale_buttons[percent].button_pressed = int(progress["text_scale"]) == percent
	scale_caption.text = "%s: now %d%%" % [Copy.SETTINGS_TEXT, int(progress["text_scale"])]
	for pace in pace_buttons:
		pace_buttons[pace].button_pressed = String(progress["pace"]) == pace
	var pace_name: String = Copy.PACE_NORMAL if String(progress["pace"]) == "normal" else Copy.PACE_SLOW
	pace_caption.text = "%s: now %s" % [Copy.SETTINGS_PACE, pace_name]
	var on: bool = bool(progress["reduce_motion"])
	motion_button.text = "%s: %s" % [Copy.SETTINGS_MOTION, Copy.ON if on else Copy.OFF]
	var buzz: bool = bool(progress.get("haptics", true))
	haptics_button.text = "%s: %s" % [Copy.SETTINGS_VIBRATION, Copy.ON if buzz else Copy.OFF]
	haptics_button.accessibility_name = haptics_button.text


func _on_scale(percent: int) -> void:
	text_scale_chosen.emit(percent)


func _on_pace(pace: String) -> void:
	pace_chosen.emit(pace)


func _on_motion() -> void:
	motion_chosen.emit(motion_button.text.ends_with(Copy.OFF))


func _on_haptics() -> void:
	haptics_chosen.emit(haptics_button.text.ends_with(Copy.OFF))


func _row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("separation", 8)
	return row


func _choice_button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(handler)
	return button


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
