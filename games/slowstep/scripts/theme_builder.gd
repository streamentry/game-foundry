extends RefCounted
## Builds the one Theme used by the whole screen, from palette.gd. Buttons get
## explicit StyleBoxFlat states, including a visible focus outline. Nothing falls
## back to Godot's default theme. The game font is Figtree (OFL, fonts/OFL.txt):
## regular for body text, bold (wght 700) for headings and button labels.

const Palette = preload("res://scripts/palette.gd")

const FONT_PATH: String = "res://fonts/body.tres"
const BOLD_WEIGHT: int = 700
const CORNER: int = 18
const BORDER: int = 2
const HEADING_TYPE: String = "Heading"

static var _body: Font = null
static var _bold: Font = null


## The game's regular-weight font (fonts/body.tres: Figtree at wght 400), loaded once and cached.
static func body_font() -> Font:
    if _body == null:
        _body = load(FONT_PATH)
    return _body


## Figtree at weight 700, for headings and button labels. Built on the body
## variation (never the raw ttf), so the weight is set in one place.
static func bold_font() -> Font:
    if _bold == null:
        var variable := FontVariation.new()
        variable.base_font = body_font()
        variable.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): BOLD_WEIGHT}
        _bold = variable
    return _bold


## high_contrast swaps ink text and borders in for moss, and a white panel, so every control edge reads.
static func build(high_contrast: bool = false) -> Theme:
    var theme := Theme.new()
    var ink: Color = Palette.HC_INK if high_contrast else Palette.INK
    var edge: Color = Palette.HC_BORDER if high_contrast else Palette.MOSS
    var disabled_text: Color = Palette.HC_DISABLED_TEXT if high_contrast else Palette.DISABLED_TEXT
    var disabled_edge: Color = Palette.HC_WASH if high_contrast else Palette.WASH
    var panel_fill: Color = Palette.HC_PANEL if high_contrast else Palette.PANEL
    theme.default_font = body_font()
    theme.default_font_size = 22
    theme.set_type_variation(HEADING_TYPE, "Label")
    theme.set_font("font", HEADING_TYPE, bold_font())
    theme.set_color("font_color", "Label", ink)
    theme.set_font("font", "Button", bold_font())
    theme.set_stylebox("normal", "Button", _box(Palette.BUTTON, edge, BORDER))
    theme.set_stylebox("hover", "Button", _box(Palette.BUTTON_HOVER, edge, BORDER))
    theme.set_stylebox("pressed", "Button", _box(Palette.BUTTON_PRESSED, ink, 3))
    theme.set_stylebox("disabled", "Button", _box(Palette.BUTTON_DISABLED, disabled_edge, 1))
    theme.set_stylebox("focus", "Button", _focus(ink))
    theme.set_color("font_color", "Button", ink)
    theme.set_color("font_hover_color", "Button", ink)
    theme.set_color("font_pressed_color", "Button", ink)
    theme.set_color("font_focus_color", "Button", ink)
    theme.set_color("font_disabled_color", "Button", disabled_text)
    theme.set_stylebox("panel", "PanelContainer", _box(panel_fill, edge, BORDER))
    theme.set_stylebox("background", "ProgressBar", _box(Palette.TRACK, Palette.TRACK, 0, 9))
    theme.set_stylebox("fill", "ProgressBar", _box(ink, ink, 0, 9))
    theme.set_stylebox("scroll", "VScrollBar", _bar(Palette.TRACK))
    theme.set_stylebox("grabber", "VScrollBar", _bar(Palette.GRABBER))
    theme.set_stylebox("grabber_highlight", "VScrollBar", _bar(ink))
    theme.set_stylebox("grabber_pressed", "VScrollBar", _bar(ink))
    return theme


## The rounded page frame the painting is drawn inside (custom-drawn, so it needs a box).
static func frame_box(high_contrast: bool = false) -> StyleBoxFlat:
    return _box(_paper(high_contrast), _edge(high_contrast), BORDER)


## The same rounded border without a fill, drawn over the painting.
static func frame_outline(high_contrast: bool = false) -> StyleBoxFlat:
    var box := _box(_paper(high_contrast), _edge(high_contrast), BORDER)
    box.draw_center = false
    return box


static func _paper(high_contrast: bool) -> Color:
    return Palette.HC_PAPER if high_contrast else Palette.PAPER


static func _edge(high_contrast: bool) -> Color:
    return Palette.HC_BORDER if high_contrast else Palette.MOSS


static func _box(bg: Color, border: Color, border_width: int, radius: int = CORNER) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = bg
    box.set_border_width_all(border_width)
    box.border_color = border
    box.set_corner_radius_all(radius)
    box.anti_aliasing = true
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


static func _focus(ink: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.draw_center = false
    box.set_border_width_all(3)
    box.border_color = ink
    box.set_corner_radius_all(CORNER)
    box.anti_aliasing = true
    return box
