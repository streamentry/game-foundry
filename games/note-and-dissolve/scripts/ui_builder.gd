extends RefCounted
## Small factories for the screen controls. Styling comes from the theme in
## palette.gd through theme type variations; nothing here sets colours directly.

const MIN_TARGET: float = 56.0


static func text(content: String, variation: String = "") -> Label:
    var label := Label.new()
    label.text = content
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if variation != "":
        label.theme_type_variation = variation
    return label


static func button(content: String, variation: String = "", accessible: String = "") -> Button:
    var b := Button.new()
    b.text = content
    b.custom_minimum_size = Vector2(0, MIN_TARGET)
    if variation != "":
        b.theme_type_variation = variation
    if accessible != "":
        b.accessibility_name = accessible
    return b


static func flow(separation: int = 8) -> HFlowContainer:
    var f := HFlowContainer.new()
    f.add_theme_constant_override("h_separation", separation)
    f.add_theme_constant_override("v_separation", separation)
    return f


static func column(separation: int = 10) -> VBoxContainer:
    var c := VBoxContainer.new()
    c.add_theme_constant_override("separation", separation)
    c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return c


static func page() -> ScrollContainer:
    var scroll := ScrollContainer.new()
    scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    return scroll


static func panel(variation: String = "PaperPanel") -> PanelContainer:
    var p := PanelContainer.new()
    p.theme_type_variation = variation
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return p
