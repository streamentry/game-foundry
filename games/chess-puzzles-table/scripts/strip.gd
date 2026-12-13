extends Control
## The strip above the board, all drawn, no words: who moves (a king in that colour), the goal
## (a tipped king for mate, a fork for winning material) and one diamond per move still to
## make, ticked once made.

const R = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/piece_art.gd")

const BADGE := Color("#3A4856")
const ON := Color("#F1EADB")
const EMBER := Color("#E8663C")

var white_moves := true
var goal := "mate"
var total := 1
var done := 0


func _init() -> void:
	custom_minimum_size = Vector2(0, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(white: bool, goal_kind: String, total_steps: int, steps_done: int) -> void:
	white_moves = white
	goal = goal_kind
	total = total_steps
	done = steps_done
	accessibility_name = "%s to move. Goal: %s. Move %d of %d." % ["White" if white else "Black",
		"checkmate" if goal == "mate" else "win material", mini(done + 1, total), total]
	queue_redraw()


func _draw() -> void:
	draw_style_box(_badge(not white_moves), Rect2(0, 2, 44, 44))
	Art.draw(self, R.KING, white_moves, Rect2(3, 4, 38, 38))
	# goal icon
	var g := Rect2(56, 2, 44, 44)
	if goal == "mate":
		draw_style_box(_badge(white_moves), g)
		Art.draw_tipped(self, not white_moves, Rect2(g.position + Vector2(3, 3), Vector2(38, 38)))
	else:
		draw_style_box(_badge(true), g)
		_draw_fork(g)
	# move diamonds, right-aligned
	var x := size.x - 14.0
	for i in range(total - 1, -1, -1):
		_diamond(Vector2(x, 24), 14.0, i < done)
		x -= 38.0


## A pale badge behind a dark piece and a dark badge behind a light one.
func _badge(pale: bool) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color("#ECE4D2") if pale else BADGE
	b.set_corner_radius_all(10)
	b.anti_aliasing = true
	return b


func _diamond(c: Vector2, r: float, ticked: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	if ticked:
		draw_colored_polygon(pts, EMBER)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, ON if not ticked else EMBER, 3.0, true)
	if ticked:
		draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(7, -5)]), Color("#1B232C"), 3.0, true)


func _draw_fork(g: Rect2) -> void:
	var c := g.get_center()
	var col := Color("#1B232C")
	draw_line(c + Vector2(0, 14), c + Vector2(0, 0), col, 3.0, true)
	draw_polyline(PackedVector2Array([c + Vector2(-12, -14), c + Vector2(-12, -2), c + Vector2(0, 2), c + Vector2(12, -2), c + Vector2(12, -14)]), col, 3.0, true)
	for dx in [-12.0, 12.0]:
		draw_circle(c + Vector2(dx, -15), 4.0, EMBER)
	draw_circle(c + Vector2(0, -6), 3.0, col)
