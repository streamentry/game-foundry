extends RefCounted
## Colours and type from DESIGN.md (Design system) plus the derived button states. One Theme is built here
## and set on the root control, so no control falls back to Godot's default theme.
## Every text colour used on a background is listed in TEXT_PAIRS (checked by
## tests/test_contrast.gd at >= 4.5:1). HC_TEXT_PAIRS is the same check for Stronger contrast, at >= 7:1.

const SAND: Color = Color("#E4E9EE")
const GROUND: Color = Color("#D2DAE1")
const GROUND_HOVER: Color = Color("#C6D0D9")
const GROUND_PRESSED: Color = Color("#B4C0CA")
const GROUND_DISABLED: Color = Color("#CBD4DC")
const TEXT_DISABLED: Color = Color("#4A5561")
const PAPER: Color = Color("#F3F6F9")
const RING_BAND: Color = Color("#C3CFD9")
const RING_LINE: Color = Color("#3E4C55")
const CENTRE: Color = Color("#2F3B42")
const INK: Color = Color("#1D262B")
const OUTLINE: Color = Color("#2F3B42")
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

## High-contrast set (Settings > Stronger contrast). Every label on these is >= 7:1 (HC_TEXT_PAIRS).
const RED_HC: Color = Color("#8A2A1E")
const RED_HC_HOVER: Color = Color("#962F21")
const RED_HC_PRESSED: Color = Color("#7A2318")
const SLATE_HC: Color = Color("#2F4A5E")
const SLATE_HC_HOVER: Color = Color("#3A5669")
const SLATE_HC_PRESSED: Color = Color("#263D4F")
const GROUND_HC: Color = Color("#EEF2F5")
const GROUND_HC_HOVER: Color = Color("#E2E8EE")
const GROUND_HC_PRESSED: Color = Color("#D2DBE3")
const GOLD_HC: Color = Color("#EBB23A")
const GOLD_HC_HOVER: Color = Color("#F2C25C")
const GOLD_HC_PRESSED: Color = Color("#F7CF78")
const TEXT_DISABLED_HC: Color = Color("#333E46")

const FONT_PATH: String = "res://fonts/Lora-Variable.ttf"
const BOLD_WEIGHT: int = 600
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

## Text pairs used when Stronger contrast is on. Checked by tests/test_contrast.gd at >= 7:1.
const HC_TEXT_PAIRS: Array = [
    [INK, SAND, "title and body text on the sand page"],
    [INK, PAPER, "how-to panel and hint text"],
    [INK, GROUND_HC, "ground buttons (high contrast)"],
    [INK, GROUND_HC_HOVER, "ground button hover (high contrast)"],
    [INK, GROUND_HC_PRESSED, "ground button pressed and selected toggles (high contrast)"],
    [TEXT_DISABLED_HC, GROUND_DISABLED, "locked session buttons (high contrast)"],
    [INK, GOLD_HC, "gold craving button label (high contrast)"],
    [INK, GOLD_HC_HOVER, "gold craving button hover (high contrast)"],
    [INK, GOLD_HC_PRESSED, "gold craving button pressed (high contrast)"],
    [WHITE, RED_HC, "red aversion button label (high contrast)"],
    [WHITE, RED_HC_HOVER, "red aversion button hover (high contrast)"],
    [WHITE, RED_HC_PRESSED, "red aversion button pressed (high contrast)"],
    [WHITE, SLATE_HC, "neutral button label (high contrast)"],
    [WHITE, SLATE_HC_HOVER, "neutral button hover (high contrast)"],
    [WHITE, SLATE_HC_PRESSED, "neutral button pressed (high contrast)"],
]


static var _body_font: Font = null
static var _bold_font: Font = null


## Lora at its regular weight: body text, status text and anything drawn by hand.
static func body_font() -> Font:
    if _body_font == null:
        _body_font = _variable_font(400)
    return _body_font


## Lora at BOLD_WEIGHT: titles and button labels.
static func bold_font() -> Font:
    if _bold_font == null:
        _bold_font = _variable_font(BOLD_WEIGHT)
    return _bold_font


static func _variable_font(weight: int) -> Font:
    var face := FontVariation.new()
    face.base_font = load(FONT_PATH)
    face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
    return face


## high_contrast swaps the button colours for the *_HC set and makes normal button outlines 2 px.
static func make_theme(high_contrast: bool = false) -> Theme:
    var theme := Theme.new()
    theme.default_font = body_font()
    theme.default_font_size = BASE_FONT
    theme.set_font("font", "TitleLabel", bold_font())
    theme.set_font("font", "Button", bold_font())
    theme.set_type_variation("TitleLabel", "Label")
    theme.set_type_variation("GoldButton", "Button")
    theme.set_type_variation("RedButton", "Button")
    theme.set_type_variation("SlateButton", "Button")
    theme.set_type_variation("PaperPanel", "PanelContainer")
    theme.set_color("font_color", "Label", INK)
    theme.set_color("font_color", "TitleLabel", INK)
    theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
    var border: int = 2 if high_contrast else 1
    var ground: Array = [GROUND_HC, GROUND_HC_HOVER, GROUND_HC_PRESSED] if high_contrast else [GROUND, GROUND_HOVER, GROUND_PRESSED]
    var gold: Array = [GOLD_HC, GOLD_HC_HOVER, GOLD_HC_PRESSED] if high_contrast else [GOLD, GOLD_HOVER, GOLD_PRESSED]
    var red: Array = [RED_HC, RED_HC_HOVER, RED_HC_PRESSED] if high_contrast else [RED, RED_HOVER, RED_PRESSED]
    var slate: Array = [SLATE_HC, SLATE_HC_HOVER, SLATE_HC_PRESSED] if high_contrast else [SLATE, SLATE_HOVER, SLATE_PRESSED]
    var disabled_text: Color = TEXT_DISABLED_HC if high_contrast else TEXT_DISABLED
    _style_button(theme, "Button", ground[0], ground[1], ground[2], GROUND_DISABLED, INK, INK, disabled_text, border)
    _style_button(theme, "GoldButton", gold[0], gold[1], gold[2], GROUND_DISABLED, INK, INK, disabled_text, border)
    _style_button(theme, "RedButton", red[0], red[1], red[2], GROUND_DISABLED, WHITE, WHITE, disabled_text, border)
    _style_button(theme, "SlateButton", slate[0], slate[1], slate[2], GROUND_DISABLED, WHITE, WHITE, disabled_text, border)
    var paper := StyleBoxFlat.new()
    paper.bg_color = PAPER
    paper.border_color = OUTLINE
    paper.set_border_width_all(2)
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
        disabled: Color, text: Color, pressed_text: Color, disabled_text: Color, border: int = 1) -> void:
    theme.set_stylebox("normal", type, _box(normal, border, 10))
    theme.set_stylebox("hover", type, _box(hover, border, 10))
    theme.set_stylebox("pressed", type, _box(pressed, border + 1, 10))
    theme.set_stylebox("disabled", type, _box(disabled, border, 10))
    theme.set_stylebox("focus", type, _box(normal, border + 3, 10))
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
