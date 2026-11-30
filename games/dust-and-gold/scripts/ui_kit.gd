extends RefCounted
## Small factories for labels and buttons. Every label wraps; every button is at least
## 56 px tall, which is above the 48 px touch minimum, and wraps long text.

const TOUCH_MIN_Y: float = 56.0


static func label(text: String, title: bool = false, small: bool = false) -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if title:
		item.theme_type_variation = "TitleLabel"
	elif small:
		item.theme_type_variation = "SmallLabel"
	return item


## wrap: long labels wrap onto lines; single-word labels keep their natural width so
## they never break inside a word (the flow container moves them to a new row instead).
static func button(text: String, wrap: bool = true) -> Button:
	var item := Button.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	item.custom_minimum_size = Vector2(0.0, TOUCH_MIN_Y)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wrap else Control.SIZE_SHRINK_BEGIN
	return item


static func column(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", separation)
	return box


static func flow(separation: int) -> HFlowContainer:
	var box := HFlowContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("h_separation", separation)
	box.add_theme_constant_override("v_separation", separation)
	return box
