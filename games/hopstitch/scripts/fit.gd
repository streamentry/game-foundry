extends RefCounted
## The play page fits every window without scrolling, and the star uses the room it has. Under
## SHORT_PX points high (such as 375x600) spacing, the title and the action row get smaller. The
## star takes the height its width allows, or what the page has left, and the tape sits directly
## under it; the spare height is shared above and below that pair. The status line reserves two
## lines in every window, so a longer message never moves the star. main.gd calls apply().

const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Star = preload("res://scripts/star.gd")

const SHORT_PX := 660.0
const STATUS_PX := 18
const TWO_LINES_GAP := 3.0
const MIN_GAP := 16.0  # the smallest hole spacing the star is drawn at, however short the page
const TALL := {"sep": 6, "action": 52.0, "tape": 44.0, "title": 25, "title_gap": -5}
const SHORT := {"sep": 3, "action": 46.0, "tape": 41.0, "title": 23, "title_gap": -7}


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX


## Sets the page's spacing and the sizes of the play screen for the window's height.
static func apply(host: Node) -> void:
	var k: Dictionary = SHORT if short(host.get_viewport_rect().size.y) else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.status.custom_minimum_size.y = two_lines(host.f_ui_bold)
	for b in [host.undo_btn, host.hint_btn, host.move_btn, host.walk_ui.back, host.walk_ui.on, host.walk_ui.play]:
		b.custom_minimum_size.y = k["action"]
	host.tape.custom_minimum_size.y = k["tape"]
	var titles: Control = host.title_label.get_parent()
	titles.add_theme_constant_override("separation", k["title_gap"])
	font_px(host.title_label, k["title"])
	_fit_star(host, k["tape"])


## The star is as tall as its width allows, or as tall as the page has room for beside the rest.
static func _fit_star(host: Node, tape_h: float) -> void:
	var margin: MarginContainer = host.margin
	var room: float = host.scroll.size.y - margin.get_theme_constant("margin_top") - margin.get_theme_constant("margin_bottom")
	var width: float = host.scroll.size.x - margin.get_theme_constant("margin_left") - margin.get_theme_constant("margin_right")
	var others: float = host.page.get_theme_constant("separation") * (host.page.get_child_count() - 1)
	for c in host.page.get_children():
		if c != host.court:
			others += (c as Control).get_combined_minimum_size().y
	var wide: float = width / Star.WIDE * Star.TALL
	var high: float = room - others - tape_h
	var tallest := 58.0 * Star.TALL  # the star's largest hole spacing
	host.star.custom_minimum_size.y = clampf(minf(wide, high), MIN_GAP * Star.TALL, tallest)


## Height of two status lines, measured in the current language: Chinese comes from a fallback
## font whose lines are taller than the main font says.
static func two_lines(f: Font) -> float:
	var px := int(round(STATUS_PX * Display.LARGE_SCALE)) if Display.large_text else STATUS_PX
	var line := I18n.t("Your turn.")
	var drawn := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).y
	return ceilf(2.0 * maxf(f.get_height(px), drawn) + TWO_LINES_GAP)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	label.set_meta(&"_display_px", px)
	var shown := int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
	label.add_theme_font_size_override(&"font_size", shown)
