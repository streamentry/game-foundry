extends RefCounted
## Builds the one Theme used by the whole screen, from palette.gd. Buttons get
## explicit StyleBoxFlat states, including a visible focus outline. Nothing falls
## back to Godot's default theme.

const Palette = preload("res://scripts/palette.gd")

const CORNER: int = 10


static func build() -> Theme:
    var theme := Theme.new()
    theme.default_font_size = 22
    theme.set_color("font_color", "Label", Palette.INK)
    theme.set_stylebox("normal", "Button", _box(Palette.BUTTON, Palette.WASH, 2))
    theme.set_stylebox("hover", "Button", _box(Palette.BUTTON_HOVER, Palette.WASH, 2))
    theme.set_stylebox("pressed", "Button", _box(Palette.BUTTON_PRESSED, Palette.INK, 3))
    theme.set_stylebox("disabled", "Button", _box(Palette.BUTTON_DISABLED, Palette.WASH, 1))
    theme.set_stylebox("focus", "Button", _focus())
    theme.set_color("font_color", "Button", Palette.INK)
    theme.set_color("font_hover_color", "Button", Palette.INK)
    theme.set_color("font_pressed_color", "Button", Palette.INK)
    theme.set_color("font_focus_color", "Button", Palette.INK)
    theme.set_color("font_disabled_color", "Button", Palette.DISABLED_TEXT)
    theme.set_stylebox("panel", "PanelContainer", _box(Palette.PANEL, Palette.PANEL, 0))
    theme.set_stylebox("background", "ProgressBar", _box(Palette.TRACK, Palette.TRACK, 0, 6))
    theme.set_stylebox("fill", "ProgressBar", _box(Palette.INK, Palette.INK, 0, 6))
    theme.set_stylebox("scroll", "VScrollBar", _bar(Palette.TRACK))
    theme.set_stylebox("grabber", "VScrollBar", _bar(Palette.GRABBER))
    theme.set_stylebox("grabber_highlight", "VScrollBar", _bar(Palette.INK))
    theme.set_stylebox("grabber_pressed", "VScrollBar", _bar(Palette.INK))
    return theme


static func _box(bg: Color, border: Color, border_width: int, radius: int = CORNER) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = bg
    box.set_border_width_all(border_width)
    box.border_color = border
    box.set_corner_radius_all(radius)
    box.content_margin_left = 16.0
    box.content_margin_right = 16.0
    box.content_margin_top = 8.0
    box.content_margin_bottom = 8.0
    return box


## Scrollbars are thin: no padding, so the bar width is set by the page, not by the text padding.
static func _bar(colour: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = colour
    box.set_corner_radius_all(4)
    box.content_margin_left = 0.0
    box.content_margin_right = 0.0
    box.content_margin_top = 0.0
    box.content_margin_bottom = 0.0
    return box


static func _focus() -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.draw_center = false
    box.set_border_width_all(3)
    box.border_color = Palette.INK
    box.set_corner_radius_all(CORNER)
    return box
