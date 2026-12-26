extends Control
## The strip above the board, all drawn, no words: who moves (a king in that colour), the goal
## (a tipped king for mate, a fork for winning material, a pawn on its way up, an equals sign
## for a draw) and one diamond per move still to make, ticked once made. For a pawn on its way
## home a diamond is a rank still to go.

const R = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/piece_art.gd")
const I18n = preload("res://scripts/i18n.gd")
const P = preload("res://scripts/puzzles.gd")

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
	accessibility_name = ", ".join([I18n.t(P.to_move(R.WHITE if white else R.BLACK)), I18n.t(P.GOALS[goal]), I18n.t("%d of %d steps") % [done, total]])
	queue_redraw()


func _draw() -> void:
	draw_style_box(_badge(not white_moves), Rect2(0, 2, 44, 44))
	Art.draw(self, R.KING, white_moves, Rect2(3, 4, 38, 38))
	# goal icon
	var g := Rect2(56, 2, 44, 44)
	if goal in ["mate1", "mate2"]:
		draw_style_box(_badge(white_moves), g)
		Art.draw_tipped(self, not white_moves, Rect2(g.position + Vector2(3, 3), Vector2(38, 38)))
	else:
		draw_style_box(_badge(goal != "promote" or not white_moves), g)
		draw_goal(self, goal, g, white_moves)
	# move diamonds, right-aligned
	var gap := minf(38.0, (size.x - 116.0) / maxf(1.0, float(total)))
	var r := minf(14.0, gap * 0.42)
	var x := size.x - r
	for i in range(total - 1, -1, -1):
		_diamond(Vector2(x, 24), r, i < done)
		x -= gap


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
		draw_polyline(PackedVector2Array([c + Vector2(-6, 0) * r / 14.0, c + Vector2(-2, 5) * r / 14.0, c + Vector2(7, -5) * r / 14.0]), Color("#1B232C"), 3.0, true)


static func draw_goal(on: CanvasItem, what: String, g: Rect2, white: bool = false) -> void:
	match what:
		"promote":
			_draw_climb(on, g, white)
		"hold":
			_draw_equal(on, g)
		_:
			_draw_fork(on, g)


## A pawn with an arrow to the top.
static func _draw_climb(on: CanvasItem, g: Rect2, white: bool) -> void:
	var ink := EMBER if white else EMBER.darkened(0.25)
	Art.draw(on, R.PAWN, white, Rect2(g.position + Vector2(-1, 8), Vector2(34, 34)))
	var x := g.position.x + 34.0
	var y := g.position.y
	on.draw_line(Vector2(x, y + 36), Vector2(x, y + 9), ink, 4.0, true)
	on.draw_polyline(PackedVector2Array([Vector2(x - 6, y + 15), Vector2(x, y + 8), Vector2(x + 6, y + 15)]), ink, 4.0, true)


## An equals sign: a draw.
static func _draw_equal(on: CanvasItem, g: Rect2) -> void:
	var c := g.get_center()
	for y in [-6.0, 6.0]:
		on.draw_line(c + Vector2(-12, y), c + Vector2(12, y), Color("#1B232C"), 5.5, true)


static func _draw_fork(on: CanvasItem, g: Rect2) -> void:
	var c := g.get_center()
	var col := Color("#1B232C")
	on.draw_line(c + Vector2(0, 14), c + Vector2(0, 0), col, 3.0, true)
	on.draw_polyline(PackedVector2Array([c + Vector2(-12, -14), c + Vector2(-12, -2), c + Vector2(0, 2), c + Vector2(12, -2), c + Vector2(12, -14)]), col, 3.0, true)
	for dx in [-12.0, 12.0]:
		on.draw_circle(c + Vector2(dx, -15), 4.0, EMBER)
	on.draw_circle(c + Vector2(0, -6), 3.0, col)
