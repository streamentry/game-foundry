extends Button
## One group on the table, drawn: the rank, how many cards it holds, a drawn star when it
## contains wild cards, and a crown once it is a canasta (seven or more). A filled brass
## crown is a natural canasta; an outlined crown is a mixed one. Yours is a Button (tap
## it to add the lifted cards); the computer's is mouse-transparent. A computer group the
## computer just laid or grew carries a filled brass dot at its top-right corner (a shape,
## not colour alone) and ", new" in its accessible name.

const CanastaCard = preload("res://scripts/canasta_card.gd")

var rank_i := 0
var count := 3
var wilds := 0
var lit := false:
	set(v):
		lit = v
		queue_redraw()
var look: Dictionary = {}
var fresh := false:
	set(v):
		fresh = v
		_refresh_name()
		queue_redraw()
var base_name := ""


func setup(r: int, n: int, w: int, l: Dictionary, interactive: bool, foot: bool = false) -> void:
	rank_i = r
	count = n
	wilds = w
	look = l
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL if interactive else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	var word: String = ["aces", "twos", "threes", "fours", "fives", "sixes", "sevens", "eights", "nines", "tens", "jacks", "queens", "kings"][r]
	var nm := "%s, %d cards" % [word.capitalize(), n]
	if w > 0:
		nm += ", %d wild" % w
	if n >= 7:
		var clean := "clean" if foot else "natural"
		nm += ", %s canasta" % (clean if w == 0 else ("dirty" if foot else "mixed"))
	if interactive:
		nm += ". Tap to add the lifted cards"
	base_name = nm
	_refresh_name()
	tooltip_text = nm
	queue_redraw()


func _refresh_name() -> void:
	accessibility_name = base_name + (", new" if fresh else "")


func _draw() -> void:
	var paper: Color = look.get("paper", Color("#F8F1DE"))
	var ink: Color = look.get("ink", Color("#1B1A14"))
	var gold: Color = look.get("select", Color("#CFA24A"))
	var gold_edge: Color = look.get("gold_edge", Color("#7A5A12"))
	var f: Font = look.get("font", get_theme_default_font())
	var canasta := count >= 7
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.2)
	sh.set_corner_radius_all(7)
	draw_style_box(sh, Rect2(Vector2(0, 2), size))
	var sb := StyleBoxFlat.new()
	sb.bg_color = paper
	sb.set_corner_radius_all(7)
	sb.anti_aliasing = true
	sb.border_color = gold if (canasta or lit) else Color(0, 0, 0, 0.3)
	sb.set_border_width_all(3 if lit else (2 if canasta else 1))
	if has_focus():
		sb.border_color = ink
		sb.set_border_width_all(3)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var w := size.x
	var h := size.y
	var rank_px := int(clampf(h * 0.38, 18, 28))
	draw_string(f, Vector2(w * 0.12, rank_px + 2.0), CanastaCard_rank(rank_i), HORIZONTAL_ALIGNMENT_LEFT, -1, rank_px, ink)
	draw_string(f, Vector2(w * 0.12, h - 5.0), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	if wilds > 0:
		CanastaCard.draw_star(self, Vector2(w * 0.78, h - 12.0), minf(w * 0.15, 8.0), gold, ink)
	if canasta:
		_crown(Vector2(w * 0.74, h * 0.2), minf(w * 0.17, 10.0), wilds == 0, gold, gold_edge)
	if fresh:
		draw_new_dot(self, Vector2(w - 4.5, 4.5), minf(minf(w, h) * 0.07, 3.6), gold, ink)


static func CanastaCard_rank(r: int) -> String:
	return ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"][r]


## A three-point crown. Filled brass for a natural canasta, an outline for a mixed one.
func _crown(c: Vector2, s: float, filled: bool, fill: Color, edge: Color) -> void:
	draw_crown(self, c, s, filled, fill, edge)


static func draw_crown(ci: CanvasItem, c: Vector2, s: float, filled: bool, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-s, s * 0.7), c + Vector2(-s, -s * 0.6), c + Vector2(-s * 0.45, 0.0),
		c + Vector2(0, -s * 0.9), c + Vector2(s * 0.45, 0.0), c + Vector2(s, -s * 0.6), c + Vector2(s, s * 0.7)])
	if filled:
		ci.draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, edge, 1.8, true)


## The "computer just laid or grew this group" dot: filled brass with a dark ring, so it
## reads on ivory and on felt. Drawn at the top-right corner of a tile.
static func draw_new_dot(ci: CanvasItem, c: Vector2, r: float, fill: Color, ring: Color) -> void:
	ci.draw_circle(c, r, fill)
	ci.draw_arc(c, r, 0.0, TAU, 16, ring, 1.0, true)
