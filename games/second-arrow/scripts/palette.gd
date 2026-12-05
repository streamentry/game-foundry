extends RefCounted
## Colours from DESIGN.md, the typeface, one Theme built in code, and every
## text/background pair the game draws. test_contrast.gd checks each pair is at
## least 4.5:1. Shapes: pill buttons, 20 px panels, a soft shadow under panels,
## and a 3 px cream focus ring set outside the button.

const FONT_PATH: String = "res://fonts/Manrope-Variable.ttf"
const BODY_PATH: String = "res://fonts/body.tres"
const BOLD_WEIGHT: int = 700

const INK: Color = Color("f4f1e8")
const INK_DARK: Color = Color("13191b")
const DISABLED_INK: Color = Color("b9c2c0")
const BACKGROUND: Color = Color("1f2a2e")
const PANEL: Color = Color("2a3a3e")
const PANEL_HOVER: Color = Color("3a4f54")
const ACCENT: Color = Color("8fb8a8")
const ACCENT_HOVER: Color = Color("a8ccbd")
const FOCUS: Color = Color("f4f1e8")

## Board colours (the ridge is drawn in code, not with the theme).
const RING: Color = Color("33474c")
const RIM: Color = Color("4d676c")
const POOL: Color = Color("3e6259")
const STEADY: Color = Color("8fb8a8")
const FIRST: Color = Color("e8c872")
const SECOND: Color = Color("d98c6a")
const HOT: Color = Color("e0533d")

## High-contrast board colours (Settings, saved as high_contrast). Every ring,
## rim, steadiness arc and arrow colour is at least 7:1 against BACKGROUND, and
## the outline is the ink colour. Shapes are the same as the default board.
const HC_RING: Color = Color("a7bbc0")
const HC_RIM: Color = Color("c0cfd3")
const HC_STEADY: Color = Color("a4d4c2")
const HC_FIRST: Color = Color("f7dc8a")
const HC_SECOND: Color = Color("f2b89e")
const HC_HOT: Color = Color("ff9c86")
const HC_OUTLINE: Color = INK
const HC_OUTLINE_WIDTH: float = 3.0

const BUTTON_HEIGHT: float = 50.0
const BODY_PX: int = 22
const SMALL_PX: int = 18
const TITLE_PX: int = 32

## Shape language. Buttons are pills: the radius is at least half the tallest
## button (about 80 px at 150% text), and Godot caps it at half the height.
const RADIUS_BUTTON: int = 40
const RADIUS_PANEL: int = 20
const FOCUS_WIDTH: int = 3
const FOCUS_OFFSET: int = 4
const SHADOW_SIZE: int = 8
const SHADOW_ALPHA: float = 0.35

const TEXT_PAIRS: Array = [
	[INK, BACKGROUND, "body and title text on the ridge background"],
	[INK, PANEL, "panel button text, normal"],
	[INK, PANEL_HOVER, "panel button text, hover and pressed"],
	[DISABLED_INK, PANEL, "disabled button text (locked stage)"],
	[INK_DARK, ACCENT, "primary button text, normal"],
	[INK_DARK, ACCENT_HOVER, "primary button text, hover and pressed"],
	[INK, BACKGROUND, "board labels drawn over the ridge"],
]

## Board colours in high-contrast mode, checked at 7:1 by test_contrast.gd.
const HC_PAIRS: Array = [
	[HC_RING, BACKGROUND, "high contrast ring on the ridge background"],
	[HC_RIM, BACKGROUND, "high contrast rim on the ridge background"],
	[HC_STEADY, BACKGROUND, "high contrast steadiness arc on the ridge background"],
	[HC_FIRST, BACKGROUND, "high contrast First Arrow on the ridge background"],
	[HC_SECOND, BACKGROUND, "high contrast Second Arrow on the ridge background"],
	[HC_HOT, BACKGROUND, "high contrast hot Second Arrow on the ridge background"],
	[HC_OUTLINE, BACKGROUND, "high contrast outline on the ridge background"],
]

static var _body_font: Font
static var _bold_font: Font


## The game typeface at regular weight (wght 400), cached. The variable font's
## default instance is ExtraLight (200), so this loads fonts/body.tres instead.
static func body_font() -> Font:
	if _body_font == null:
		_body_font = load(BODY_PATH)
	return _body_font


## The same typeface at bold weight (variable font, wght 700), cached.
static func bold_font() -> Font:
	if _bold_font == null:
		var variation := FontVariation.new()
		variation.base_font = load(FONT_PATH)
		var wght_tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
		variation.variation_opentype = {wght_tag: BOLD_WEIGHT}
		_bold_font = variation
	return _bold_font


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_font("font", "TitleLabel", bold_font())
	theme.set_font("font", "Button", bold_font())
	for type_name in ["Label", "TitleLabel", "SmallLabel"]:
		theme.set_color("font_color", type_name, INK)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", DISABLED_INK)
	theme.set_color("font_color", "PrimaryButton", INK_DARK)
	theme.set_color("font_hover_color", "PrimaryButton", INK_DARK)
	theme.set_color("font_pressed_color", "PrimaryButton", INK_DARK)
	theme.set_color("font_focus_color", "PrimaryButton", INK_DARK)
	theme.set_stylebox("normal", "Button", _pill(PANEL))
	theme.set_stylebox("hover", "Button", _pill(PANEL_HOVER))
	theme.set_stylebox("pressed", "Button", _pill(PANEL_HOVER))
	theme.set_stylebox("disabled", "Button", _pill(PANEL))
	theme.set_stylebox("focus", "Button", _focus_ring())
	theme.set_stylebox("normal", "PrimaryButton", _pill(ACCENT))
	theme.set_stylebox("hover", "PrimaryButton", _pill(ACCENT_HOVER))
	theme.set_stylebox("pressed", "PrimaryButton", _pill(ACCENT_HOVER))
	theme.set_stylebox("focus", "PrimaryButton", _focus_ring())
	_style_scrollbar(theme)
	apply_scale(theme, 1.0)
	return theme


## Thin scrollbar: a low-contrast track and a visible grabber in the palette.
static func _style_scrollbar(theme: Theme) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(PANEL, 0.5)
	track.set_corner_radius_all(3)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(ACCENT, 0.75)
	grabber.set_corner_radius_all(3)
	var grabber_active := StyleBoxFlat.new()
	grabber_active.bg_color = ACCENT_HOVER
	grabber_active.set_corner_radius_all(3)
	for type_name in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type_name, track)
		theme.set_stylebox("scroll_focus", type_name, track)
		theme.set_stylebox("grabber", type_name, grabber)
		theme.set_stylebox("grabber_highlight", type_name, grabber_active)
		theme.set_stylebox("grabber_pressed", type_name, grabber_active)
		theme.set_constant("scroll_size", type_name, 8)

## Sets every font size on the theme for a text scale (1.0, 1.25 or 1.5).
static func apply_scale(theme: Theme, scale_value: float) -> void:
	var body: int = roundi(BODY_PX * scale_value)
	theme.default_font_size = body
	for type_name in ["Label", "Button", "PrimaryButton"]:
		theme.set_font_size("font_size", type_name, body)
	theme.set_font_size("font_size", "TitleLabel", roundi(TITLE_PX * scale_value))
	theme.set_font_size("font_size", "SmallLabel", roundi(SMALL_PX * scale_value))


## The centred card for overlays: panel fill, 20 px corners, no border, and a
## soft shadow so it lifts off the dimmed ridge.
static func card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(RADIUS_PANEL)
	style.set_content_margin_all(10)
	style.shadow_color = Color(0.0, 0.0, 0.0, SHADOW_ALPHA)
	style.shadow_size = SHADOW_SIZE
	return style


## A pill-shaped button fill. Normal buttons have no border.
static func _pill(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(RADIUS_BUTTON)
	style.set_content_margin_all(10)
	return style


## Focus ring: a 3 px cream outline drawn just outside the button, so it sits on
## the dark ground (not on the sage or panel fill) and stays visible on both.
static func _focus_ring() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_corner_radius_all(RADIUS_BUTTON + FOCUS_OFFSET)
	style.set_border_width_all(FOCUS_WIDTH)
	style.border_color = FOCUS
	style.set_expand_margin_all(FOCUS_OFFSET)
	return style
