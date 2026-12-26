extends RefCounted
## The play page fits every window without scrolling, and the board uses the room it has.
## Under SHORT_PX points high (such as 375x600), and with Larger text, spacing, the title and the
## action row get smaller; the buttons never go under 44 pt. The board takes the largest square its
## width allows, or what the page has left. The status line reserves two lines in every window, so
## the board never moves when a status gets longer. main.gd calls apply().

const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Board = preload("res://scripts/board.gd")

const SHORT_PX := 660.0
const STATUS_PX := 18
const TWO_LINES_GAP := 3.0
const MAX_UNIT := 92.0  # as in board.gd
const MIN_UNIT := 40.0  # the smallest point spacing the board is drawn at, however short the page
const TALL := {"sep": 8, "action": 52.0, "title": 28, "title_gap": -4, "pad": 12.0, "vsep": 8, "top": 8, "bottom": 10}
const SHORT := {"sep": 3, "action": 46.0, "title": 24, "title_gap": -6, "pad": 9.0, "vsep": 4, "top": 4, "bottom": 6}


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX


## Sets the page's spacing and the sizes of the play screen for the window's height.
static func apply(host: Node) -> void:
	if host.board == null or host.status == null or host.undo_btn == null or host.title_label == null:
		return  # the page is still being built
	var k: Dictionary = SHORT if short(host.get_viewport_rect().size.y) or Display.large_text else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.status.custom_minimum_size.y = two_lines(host.f_ui_bold)
	for b in [host.undo_btn, host.hint_btn, host.again_btn]:
		b.custom_minimum_size.y = k["action"]
		# Smaller side padding keeps the three words on one row before the row wraps.
		for state in ["normal", "hover", "pressed", "disabled"]:
			var face := b.get_theme_stylebox(state) as StyleBoxFlat
			face.content_margin_left = k["pad"]
			face.content_margin_right = k["pad"]
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", k["bottom"])
	host.undo_btn.get_parent().add_theme_constant_override("v_separation", k["vsep"])
	# The round "?" is as tall as its font, not its padding, so the header keeps one row.
	for state in ["normal", "hover", "pressed"]:
		var round_face := host.help_btn.get_theme_stylebox(state) as StyleBoxFlat
		round_face.content_margin_top = 0.0
		round_face.content_margin_bottom = 0.0
	var titles: Control = host.title_label.get_parent()
	titles.add_theme_constant_override("separation", k["title_gap"])
	font_px(host.title_label, k["title"])
	_fit_board(host)


## The board is as tall as its width asks for, or as the page has left beside everything else.
static func _fit_board(host: Node) -> void:
	var margin: MarginContainer = host.margin
	var room: float = host.scroll.size.y - margin.get_theme_constant("margin_top") - margin.get_theme_constant("margin_bottom")
	var width: float = host.scroll.size.x - margin.get_theme_constant("margin_left") - margin.get_theme_constant("margin_right")
	var others: float = host.page.get_theme_constant("separation") * (host.page.get_child_count() - 1)
	for c in host.page.get_children():
		if c != host.court:
			others += (c as Control).get_combined_minimum_size().y
	others += host.court.get_theme_constant("separation") + host.status.get_combined_minimum_size().y
	var least := 6.0 * MIN_UNIT + 2.0 * Board.PAD
	host.board.custom_minimum_size.y = clampf(room - others, least, maxf(least, minf(width, 6.0 * MAX_UNIT + 2.0 * Board.PAD)))


## Height of two status lines, measured in the current language: Chinese comes from a fallback
## font whose lines are taller than the main font says.
static func two_lines(f: Font) -> float:
	var px := int(round(STATUS_PX * Display.LARGE_SCALE)) if Display.large_text else STATUS_PX
	var line := I18n.t("Too far. A stone moves one step along a line.")
	var drawn := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).y
	return ceilf(2.0 * maxf(f.get_height(px), drawn) + TWO_LINES_GAP)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	label.set_meta(&"_display_px", px)
	var shown := int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
	label.add_theme_font_size_override(&"font_size", shown)
