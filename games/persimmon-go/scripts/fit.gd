extends RefCounted
## The play screen fits the window. The board is the full width of the window (a square), or, when
## the height is short, the largest square the page has left. Any spare height is shared round the
## title, round the tray and under the buttons, so there is no dead band. The title shrinks to fit the header.
## Under SHORT_PX points high (such as 375x600), and with Larger text, spacing shrinks; the action
## buttons never go under 44 pt. main.gd calls apply().

const Display = preload("res://scripts/kit/display.gd")
const Board = preload("res://scripts/board.gd")

const SHORT_PX := 660.0
# Where a tall screen's spare height goes: round the title, round the tray, under the buttons.
const HEAD := 0.35
const TRAY := 0.45
const FOOT := 0.2
const TALL := {"sep": 8, "action": 52.0, "top": 8, "bottom": 10}
const SHORT := {"sep": 4, "action": 46.0, "top": 4, "bottom": 6}
const MIN_SIDE := 6.0 * 40.0 + Board.PAD * 2.0  # six points of 40 pt, however short the page
const MAX_SIDE := 8.0 * Board.MAX_UNIT + Board.PAD * 2.0
const TITLE_PX := 28
const TITLE_MIN_PX := 18
const HEADER_GAPS := 8.0 * 2.0 + 2.0 * 14.0 + 2.0  # between the title, "?" and Menu, and the insets


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX or Display.large_text


## Sets the page's spacing, the action heights, the title size and the board's square.
static func apply(host: Node) -> void:
	if host.board == null or host.tray == null or host.undo_btn == null or host.scroll == null:
		return  # the page is still being built
	var view: Vector2 = host.get_viewport_rect().size
	var k: Dictionary = SHORT if short(view.y) else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	for b in [host.undo_btn, host.mid_btn, host.last_btn, host.nell_btn]:
		b.custom_minimum_size.y = k["action"]
	fit_title(host, view.x)
	var header: Control = host.page.get_child(0)
	var under: Control = host.tray.get_parent()
	header.custom_minimum_size.y = 0.0
	under.custom_minimum_size.y = 0.0
	var side := board_side(host, view, k)
	host.board.custom_minimum_size = Vector2(side, side)
	var spare := spare_height(host, view, k, side)
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", int(k["bottom"] + spare * FOOT))
	header.custom_minimum_size.y = header.get_combined_minimum_size().y + floorf(spare * HEAD)
	under.custom_minimum_size.y = under.get_combined_minimum_size().y + floorf(spare * TRAY)


## Usable width and height of the window for the page (safe-area insets already removed).
static func _usable(host: Node, view: Vector2) -> Vector2:
	return Vector2(view.x + host.scroll.offset_right - host.scroll.offset_left,
		view.y + host.scroll.offset_bottom - host.scroll.offset_top)


## Height of everything on the page except the board, with the separations.
static func _others(host: Node, k: Dictionary) -> float:
	var others: float = float(k["sep"]) * (host.page.get_child_count() - 1)
	for c in host.page.get_children():
		if c != host.board and (c as Control).visible:
			others += (c as Control).get_combined_minimum_size().y
	return others


## The board's side: the window's width, or what the height leaves after everything else.
static func board_side(host, view: Vector2, k: Dictionary) -> float:
	var use := _usable(host, view)
	var room: float = use.y - float(k["top"]) - float(k["bottom"]) - _others(host, k)
	return clampf(minf(use.x, room), MIN_SIDE, maxf(MIN_SIDE, MAX_SIDE))


## Height left over when the board has its side.
static func spare_height(host, view: Vector2, k: Dictionary, side: float) -> float:
	var use := _usable(host, view)
	var spare: float = use.y - float(k["top"]) - float(k["bottom"]) - _others(host, k) - side
	return maxf(0.0, spare)


## Shrinks the title (never below TITLE_MIN_PX) until it fits beside the "?" and Menu buttons.
static func fit_title(host, width: float) -> void:
	var text: String = host.title_label.text
	var avail: float = width - HEADER_GAPS - host.help_btn.get_combined_minimum_size().x - host.menu_btn.get_combined_minimum_size().x
	var px := TITLE_PX
	while px > TITLE_MIN_PX and host.f_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > avail:
		px -= 1
	font_px(host.title_label, px)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	label.set_meta(&"_display_px", px)
	label.add_theme_font_size_override(&"font_size", shown(px))


## The drawn size of a base size: larger with Larger text.
static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
