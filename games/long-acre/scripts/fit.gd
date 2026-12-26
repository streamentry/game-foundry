extends RefCounted
## Short windows (under SHORT_PX points high, such as 375x600) fit the whole play page without
## scrolling: spacing, the balance bar, the title, the plaque count, the hedge squares and the
## action row get smaller. The status line reserves room for two lines in every window, so a
## longer message never moves the board. main.gd calls apply() when the page is built or resized.

const Display = preload("res://scripts/kit/display.gd")
const Field = preload("res://scripts/field.gd")

const SHORT_PX := 660.0
const STATUS_PX := 18
const TWO_LINES_GAP := 3.0
const TALL := {"sep": 8, "top": 8, "bottom": 12, "balance": 16.0, "action": 52.0, "title": 26,
	"title_gap": -2, "cell": 45.0}
const SHORT := {"sep": 4, "top": 4, "bottom": 4, "balance": 12.0, "action": 46.0, "title": 24,
	"title_gap": -4, "cell": 44.0}


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX


## Sets the page's spacing and the sizes of the play screen for the window's height.
static func apply(host: Node) -> void:
	var k: Dictionary = SHORT if short(host.get_viewport_rect().size.y) else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", k["bottom"])
	host.balance.custom_minimum_size.y = k["balance"]
	host.status.custom_minimum_size.y = two_lines(host.f_ui_bold)
	for b in [host.undo_btn, host.hint_btn, host.lanes_btn, host.walk_ui.back, host.walk_ui.on, host.walk_ui.play]:
		b.custom_minimum_size.y = k["action"]
	var titles: Control = host.title_label.get_parent()
	titles.add_theme_constant_override("separation", k["title_gap"])
	font_px(host.title_label, k["title"])
	host.field.cell = k["cell"]
	host.field.custom_minimum_size.y = host.field.n * k["cell"] + Field.PAD * 2.0


## Height of two lines of the status font.
static func two_lines(f: Font) -> float:
	var px := int(round(STATUS_PX * Display.LARGE_SCALE)) if Display.large_text else STATUS_PX
	return 2.0 * f.get_height(px) + TWO_LINES_GAP


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	label.set_meta(&"_display_px", px)
	var shown := int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
	label.add_theme_font_size_override(&"font_size", shown)
