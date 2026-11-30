extends RefCounted
## Original palette, tier metadata and small style helpers for Twin Frames.
## Hex values and contrast ratios are documented in DESIGN.md.

const BG: Color = Color("#12101C")
const PANEL: Color = Color("#1E1B33")
const PANEL_EDGE: Color = Color("#3B3760")
const SLOT: Color = Color("#151226")
const BUTTON: Color = Color("#2A2648")
const BUTTON_HOVER: Color = Color("#353062")
const BUTTON_PRESSED: Color = Color("#211D3D")
const INK: Color = Color("#F3EFE4")
const INK_MUTED: Color = Color("#C9C3DC")
const DARK_INK: Color = Color("#12101C")
const FRAME_A: Color = Color("#7FD6FF")
const FRAME_B: Color = Color("#FFC45C")
const LINK: Color = Color("#FF8FB1")
const FOCUS: Color = Color("#FFFFFF")

## Index 0 is unused (empty cell). Glyphs are Latin-1 so they render in the default font.
const TIER_NAMES: Array = ["", "Pinhole", "Glint", "Flare", "Halo", "Prism", "Aurora", "Eclipse", "Supernova"]
const TIER_GLYPHS: Array = ["", "·", "*", "+", "o", "%", "~", "@", "#"]
const TIER_FILL: Array = ["", "#3A4A78", "#3D5A8C", "#7FA0D6", "#B9D3F0", "#F2D98C", "#9FE3C4", "#C8B4F0", "#FFF6D6"]
const TIER_LIGHT_INK: Array = [false, true, true, false, false, false, false, false, false]


static func tier_fill(tier: int) -> Color:
    return Color(TIER_FILL[clampi(tier, 1, 8)])


static func tier_ink(tier: int) -> Color:
    return INK if TIER_LIGHT_INK[clampi(tier, 1, 8)] else DARK_INK


static func box(fill: Color, edge: Color, width: int, radius: int) -> StyleBoxFlat:
    var shape := StyleBoxFlat.new()
    shape.bg_color = fill
    shape.border_color = edge
    shape.set_border_width_all(width)
    shape.set_corner_radius_all(radius)
    shape.set_content_margin_all(4)
    return shape


## Styles a Button for normal, hover, pressed, disabled and keyboard focus.
static func style_button(button: Button, fill: Color, ink: Color) -> void:
    button.add_theme_stylebox_override("normal", box(fill, PANEL_EDGE, 1, 12))
    button.add_theme_stylebox_override("hover", box(fill.lightened(0.08), PANEL_EDGE, 1, 12))
    button.add_theme_stylebox_override("pressed", box(fill.darkened(0.1), PANEL_EDGE, 1, 12))
    button.add_theme_stylebox_override("disabled", box(fill.darkened(0.25), PANEL_EDGE, 1, 12))
    var focus := box(Color(0, 0, 0, 0), FOCUS, 3, 12)
    button.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        button.add_theme_color_override(mode, ink)
