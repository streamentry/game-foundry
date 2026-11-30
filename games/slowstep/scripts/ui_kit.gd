extends RefCounted
## Control builders for Slowstep. Each text node records its base font size and
## minimum height, so apply_scale can rescale the whole screen when the player
## changes text size.

const Palette = preload("res://scripts/palette.gd")

const MIN_TARGET: float = 48.0


static func track(node: Control, base_font: int, base_min_h: float = 0.0) -> void:
    node.set_meta("base_font", base_font)
    if base_min_h > 0.0:
        node.set_meta("base_min_h", base_min_h)


static func label(text: String, base_font: int, wrap: bool = true) -> Label:
    var node := Label.new()
    node.text = text
    node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
    node.add_theme_font_size_override("font_size", base_font)
    track(node, base_font)
    return node


## Headings use the Heading type variation, which the theme sets to bold.
static func heading(text: String, base_font: int, wrap: bool = true) -> Label:
    var node := label(text, base_font, wrap)
    node.theme_type_variation = &"Heading"
    return node


static func button(text: String, base_font: int, min_h: float) -> Button:
    var node := Button.new()
    node.text = text
    var height: float = maxf(min_h, MIN_TARGET)
    node.custom_minimum_size = Vector2(0.0, height)
    node.add_theme_font_size_override("font_size", base_font)
    track(node, base_font, height)
    return node


static func apply_scale(node: Node, scale: float) -> void:
    if node is Control and node.has_meta("base_font"):
        var control := node as Control
        control.add_theme_font_size_override("font_size", roundi(float(node.get_meta("base_font")) * scale))
        if node.has_meta("base_min_h"):
            control.custom_minimum_size.y = float(node.get_meta("base_min_h")) * scale
    for child in node.get_children():
        apply_scale(child, scale)
