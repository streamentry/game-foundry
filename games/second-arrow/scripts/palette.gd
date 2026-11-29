extends RefCounted
## Colours from DESIGN.md, one Theme built in code, and every text/background
## pair the game draws. test_contrast.gd checks each pair is at least 4.5:1.

const INK: Color = Color("f4f1e8")
const INK_DARK: Color = Color("13191b")
const DISABLED_INK: Color = Color("b9c2c0")
const BACKGROUND: Color = Color("1f2a2e")
const PANEL: Color = Color("2a3a3e")
const PANEL_HOVER: Color = Color("3a4f54")
const ACCENT: Color = Color("8fb8a8")
const ACCENT_HOVER: Color = Color("a8ccbd")
const FOCUS: Color = Color("f4f1e8")
const BUTTON_HEIGHT: float = 50.0
const BODY_PX: int = 22
const SMALL_PX: int = 18
const TITLE_PX: int = 32

const TEXT_PAIRS: Array = [
	[INK, BACKGROUND, "body and title text on the ridge background"],
	[INK, PANEL, "panel button text, normal"],
	[INK, PANEL_HOVER, "panel button text, hover and pressed"],
	[DISABLED_INK, PANEL, "disabled button text (locked stage)"],
	[INK_DARK, ACCENT, "primary button text, normal"],
	[INK_DARK, ACCENT_HOVER, "primary button text, hover and pressed"],
	[INK, BACKGROUND, "board labels drawn over the ridge"],
]


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_type_variation("PrimaryButton", "Button")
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
	theme.set_stylebox("normal", "Button", _box(PANEL))
	theme.set_stylebox("hover", "Button", _box(PANEL_HOVER))
	theme.set_stylebox("pressed", "Button", _box(PANEL_HOVER))
	theme.set_stylebox("disabled", "Button", _box(PANEL))
	theme.set_stylebox("focus", "Button", _box(PANEL, true))
	theme.set_stylebox("normal", "PrimaryButton", _box(ACCENT))
	theme.set_stylebox("hover", "PrimaryButton", _box(ACCENT_HOVER))
	theme.set_stylebox("pressed", "PrimaryButton", _box(ACCENT_HOVER))
	theme.set_stylebox("focus", "PrimaryButton", _box(ACCENT, true))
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


## The centred card for overlays: panel fill, rounded, with inner padding.
static func card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(16)
	style.set_content_margin_all(10)
	style.set_border_width_all(2)
	style.border_color = ACCENT
	return style


static func _box(fill: Color, focus: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	if focus:
		style.set_border_width_all(4)
		style.border_color = FOCUS
	return style
