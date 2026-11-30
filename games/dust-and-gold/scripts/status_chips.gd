extends HFlowContainer
## Compact status values for the garden: each is a shape glyph and a short text label.
## Labels never wrap inside a word; the flow moves a chip to the next row instead.

const Glyph = preload("res://scripts/glyph.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

var labels: Array = []


func _init() -> void:
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 4)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## entries: [[shape, starting text], ...]. Call once; later calls use set_text.
func build(entries: Array) -> void:
	for entry in entries:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 6)
		chip.add_child(Glyph.new(int(entry[0])))
		var label: Label = UiKit.label(String(entry[1]), false, true)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		label.add_to_group("primary")
		chip.add_child(label)
		chip.add_to_group("primary")
		add_child(chip)
		labels.append(label)


func set_text(index: int, text: String) -> void:
	if index >= 0 and index < labels.size():
		labels[index].text = text
