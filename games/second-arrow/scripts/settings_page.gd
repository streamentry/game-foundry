extends "res://scripts/page.gd"
## Settings: pace, text size, reduce motion and high contrast. Changes are saved at once.
## Reduce motion draws and taps arrows on straight approach lines (ridge_board.gd).
## High contrast draws the board in brighter colours with an ink outline.
## It never changes the rules.

const Progress = preload("res://scripts/progress.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

var _pace_button: Button
var _size_buttons: Dictionary = {}
var _motion_button: Button
var _contrast_button: Button


func build() -> void:
	add_text("Settings", "title")
	_pace_button = add_button("", _toggle_pace, "")
	add_text("Text size", "small")
	var row: Array = []
	for percent in Progress.TEXT_PERCENTS:
		var button: Button = make_button("%d%%" % percent, _set_text_size.bind(percent),
			"Text size %d percent" % percent)
		_size_buttons[percent] = button
		row.append(button)
	add_row(row)
	_motion_button = add_button("", _toggle_motion, "")
	_contrast_button = add_button("", _toggle_contrast, "")
	# Usage statistics switch; null and nothing added in builds without telemetry config.
	var share: BaseButton = Telemetry.switch_in(column)
	if share != null:
		share.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.move_child(share, _contrast_button.get_index() + 1)
	add_text("A saved run keeps the pace it started with. Changes apply right away.", "small")
	add_button("Back", func() -> void: app.open("play"), "Back to the stage you were playing")


func show_page() -> void:
	var data: Dictionary = app.progress
	var pace: String = app.current_pace()
	var other: String = Progress.PACE_NORMAL if pace == Progress.PACE_SLOW else Progress.PACE_SLOW
	_pace_button.text = "Pace: %s" % app.pace_name()
	_pace_button.accessibility_name = "Pace is %s. Press to switch to %s." % [
		pace, other,
	]
	var percent: int = int(data.get("text_percent", 100))
	for key in _size_buttons:
		var button: Button = _size_buttons[key]
		var current: bool = key == percent
		button.text = "%d%% (current)" % key if current else "%d%%" % key
	var reduced: bool = bool(data.get("reduce_motion", false))
	_motion_button.text = "Reduce motion: %s" % ("on" if reduced else "off")
	_motion_button.accessibility_name = "Reduce motion is %s. Press to switch." % ("on" if reduced else "off")
	var contrast: bool = bool(data.get("high_contrast", false))
	_contrast_button.text = "High contrast: %s" % ("on" if contrast else "off")
	_contrast_button.accessibility_name = "High contrast is %s. Press to switch." % ("on" if contrast else "off")


func _toggle_pace() -> void:
	var next: String = Progress.PACE_NORMAL if app.current_pace() == Progress.PACE_SLOW else Progress.PACE_SLOW
	app.set_progress(Progress.with_pace(app.progress, next))
	show_page()


func _set_text_size(percent: int) -> void:
	var data: Dictionary = app.progress
	app.set_progress(Progress.with_settings(data, percent, bool(data.get("reduce_motion", false))))
	app.apply_text_scale(float(percent) / 100.0)
	show_page()


func _toggle_motion() -> void:
	var data: Dictionary = app.progress
	app.set_progress(Progress.with_settings(data, int(data.get("text_percent", 100)),
		not bool(data.get("reduce_motion", false))))
	show_page()


func _toggle_contrast() -> void:
	var data: Dictionary = app.progress
	app.set_progress(Progress.with_high_contrast(data, not bool(data.get("high_contrast", false))))
	show_page()
