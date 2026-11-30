extends RefCounted
## Colours from DESIGN.md plus the derived button states. One Theme is built here
## and set on the root control, so no control falls back to Godot's default theme.
## Every text colour used on a background is listed in TEXT_PAIRS (checked by
## tests/test_contrast.gd at >= 4.5:1).

const SAND: Color = Color("#F4EFE6")
const GROUND: Color = Color("#E9E1CF")
const GROUND_HOVER: Color = Color("#DFD6C2")
const GROUND_PRESSED: Color = Color("#CBBFA6")
const GROUND_DISABLED: Color = Color("#D8D0BD")
const TEXT_DISABLED: Color = Color("#4B4740")
const PAPER: Color = Color("#FBF8F1")
const RING_BAND: Color = Color("#DCD1B8")
const RING_LINE: Color = Color("#3E4C55")
const CENTRE: Color = Color("#2F3B42")
const INK: Color = Color("#1D262B")
const OUTLINE: Color = Color("#2A1E0C")
const GOLD: Color = Color("#E0A526")
const GOLD_HOVER: Color = Color("#EDB744")
const GOLD_PRESSED: Color = Color("#C98E14")
const RED: Color = Color("#B8402F")
const RED_HOVER: Color = Color("#C4503F")
const RED_PRESSED: Color = Color("#9C3426")
const SLATE: Color = Color("#4E6B82")
const SLATE_HOVER: Color = Color("#46607A")
const SLATE_PRESSED: Color = Color("#3A5066")
const WHITE: Color = Color("#FFFFFF")

const BASE_FONT: int = 22
const TITLE_FONT: int = 28

const TEXT_PAIRS: Array = [
    [INK, SAND, "title and body text on the sand page"],
    [INK, PAPER, "how-to panel and hint text"],
    [INK, GROUND, "courtyard status text and held number; ground buttons"],
    [INK, GROUND_HOVER, "ground button hover"],
    [INK, GROUND_PRESSED, "ground button pressed and selected toggles"],
    [TEXT_DISABLED, GROUND_DISABLED, "locked session buttons (disabled)"],
    [INK, GOLD, "gold craving button label"],
    [INK, GOLD_HOVER, "gold craving button hover"],
    [INK, GOLD_PRESSED, "gold craving button pressed"],
    [WHITE, RED, "red aversion button label"],
    [WHITE, RED_HOVER, "red aversion button hover"],
    [WHITE, RED_PRESSED, "red aversion button pressed"],
    [WHITE, SLATE, "neutral button label"],
    [WHITE, SLATE_HOVER, "neutral button hover"],
    [WHITE, SLATE_PRESSED, "neutral button pressed"],
]


static func make_theme() -> Theme:
    var theme := Theme.new()
    theme.default_font_size = BASE_FONT
    theme.set_type_variation("TitleLabel", "Label")
    theme.set_type_variation("GoldButton", "Button")
    theme.set_type_variation("RedButton", "Button")
    theme.set_type_variation("SlateButton", "Button")
    theme.set_type_variation("PaperPanel", "PanelContainer")
    theme.set_color("font_color", "Label", INK)
    theme.set_color("font_color", "TitleLabel", INK)
    theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
    _style_button(theme, "Button", GROUND, GROUND_HOVER, GROUND_PRESSED, GROUND_DISABLED, INK, INK, TEXT_DISABLED)
    _style_button(theme, "GoldButton", GOLD, GOLD_HOVER, GOLD_PRESSED, GROUND_DISABLED, INK, INK, TEXT_DISABLED)
    _style_button(theme, "RedButton", RED, RED_HOVER, RED_PRESSED, GROUND_DISABLED, WHITE, WHITE, TEXT_DISABLED)
    _style_button(theme, "SlateButton", SLATE, SLATE_HOVER, SLATE_PRESSED, GROUND_DISABLED, WHITE, WHITE, TEXT_DISABLED)
    var paper := StyleBoxFlat.new()
    paper.bg_color = PAPER
    paper.border_color = OUTLINE
    paper.set_border_width_all(1)
    paper.set_corner_radius_all(10)
    paper.set_content_margin_all(12)
    theme.set_stylebox("panel", "PaperPanel", paper)
    _style_scrollbar(theme, "VScrollBar")
    _style_scrollbar(theme, "HScrollBar")
    set_scale(theme, 1.0)
    return theme


## Thin track with a visible grabber, both in INK at low opacity (not Godot's default grey).
static func _style_scrollbar(theme: Theme, type: String) -> void:
    var track := StyleBoxFlat.new()
    track.bg_color = Color(INK, 0.10)
    track.set_corner_radius_all(4)
    track.content_margin_left = 3
    track.content_margin_right = 3
    track.content_margin_top = 3
    track.content_margin_bottom = 3
    theme.set_stylebox("scroll", type, track)
    theme.set_stylebox("scroll_focus", type, track)
    var grab := StyleBoxFlat.new()
    grab.bg_color = Color(INK, 0.45)
    grab.set_corner_radius_all(4)
    grab.content_margin_left = 3
    grab.content_margin_right = 3
    grab.content_margin_top = 3
    grab.content_margin_bottom = 3
    theme.set_stylebox("grabber", type, grab)
    var hi := grab.duplicate() as StyleBoxFlat
    hi.bg_color = Color(INK, 0.6)
    theme.set_stylebox("grabber_highlight", type, hi)
    theme.set_stylebox("grabber_pressed", type, hi)
    theme.set_constant("minimum_grab_thickness", type, 12)


## Rescales every font size in the theme (body 22 px and up, title 28 px).
static func set_scale(theme: Theme, scale: float) -> void:
    theme.default_font_size = roundi(BASE_FONT * scale)
    theme.set_font_size("font_size", "Label", roundi(BASE_FONT * scale))
    theme.set_font_size("font_size", "TitleLabel", roundi(TITLE_FONT * scale))
    theme.set_font_size("font_size", "Button", roundi(BASE_FONT * scale))


static func _style_button(theme: Theme, type: String, normal: Color, hover: Color, pressed: Color,
        disabled: Color, text: Color, pressed_text: Color, disabled_text: Color) -> void:
    theme.set_stylebox("normal", type, _box(normal, 1, 10))
    theme.set_stylebox("hover", type, _box(hover, 1, 10))
    theme.set_stylebox("pressed", type, _box(pressed, 2, 10))
    theme.set_stylebox("disabled", type, _box(disabled, 1, 10))
    theme.set_stylebox("focus", type, _box(normal, 4, 10))
    theme.set_color("font_color", type, text)
    theme.set_color("font_hover_color", type, text)
    theme.set_color("font_focus_color", type, text)
    theme.set_color("font_pressed_color", type, pressed_text)
    theme.set_color("font_hover_pressed_color", type, pressed_text)
    theme.set_color("font_disabled_color", type, disabled_text)
    theme.set_constant("h_separation", type, 6)
    theme.set_constant("outline_size", type, 0)


static func _box(background: Color, border_width: int, radius: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = background
    box.border_color = OUTLINE
    box.set_border_width_all(border_width)
    box.set_corner_radius_all(radius)
    box.set_content_margin(SIDE_LEFT, 10)
    box.set_content_margin(SIDE_RIGHT, 10)
    box.set_content_margin(SIDE_TOP, 2)
    box.set_content_margin(SIDE_BOTTOM, 2)
    return box
