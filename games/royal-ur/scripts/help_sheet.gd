extends "res://scripts/sheet.gd"
## "?": the rules in three drawn steps, the route drawn on a small board, a key for every mark
## on the board and tray, why the last hint was given, and how to check the app dice.

const Art = preload("res://scripts/art.gd")
const Words = preload("res://scripts/words.gd")
const Rules = preload("res://scripts/rules.gd")
const DiceSheet = preload("res://scripts/dice_sheet.gd")
const Board = preload("res://scripts/board.gd")

## Every mark a player can see, in the order of the key.
const MARKS := ["ivory", "stone", "rosette", "safe", "movable", "ghost", "way", "capture", "trail", "risk", "point", "waiting", "finished", "ornament"]
## The side of one square on the small board of the route.
const ROUTE_SQUARE := 40.0

var why: Label


func fill() -> void:
	heading.text = I18n.k("Help")
	section(I18n.k("How to play"))
	_step(1, _paint_throw, I18n.k("Throw the four dice. The white points give 0 to 4 steps."))
	_step(2, _paint_move, I18n.k("Move one piece that many steps. Tap it once to see where it lands, again to move."))
	_step(3, _paint_win, I18n.k("A rosette gives another throw. Landing on a rival sends it back. Bring every piece off to win."))
	_route(I18n.k("Down your side, up the middle, then two more squares on your side, and off."))
	var fine := Ui.card(body, 6)
	fine.get_parent().name = "Fine"
	for line: String in [I18n.k("If a piece can move, one must move."), I18n.k("Leaving the board takes the exact throw."),
			I18n.k("There is no take-back: with app dice the next throw is already fixed.")]:
		Ui.text(fine, line)

	section(I18n.k("The marks"))
	var alone: bool = app.flow.has_game() and app.flow.level() >= 0
	var lines := {
		"ivory": I18n.k("Your pieces: ivory, on the left.") if alone else I18n.k("Ivory piece: the left side."),
		"stone": I18n.k("The computer's pieces: stone with a ring, on the right.") if alone else I18n.k("Stone piece with a ring: the right side."),
		"rosette": I18n.k("Rosette: throw again."),
		"safe": I18n.k("Ringed rosette: a piece on it is safe."),
		"movable": I18n.k("Gold ring: this piece can move."),
		"ghost": I18n.k("Faint piece: where it will land."),
		"way": I18n.k("Dotted line: the way the piece will go."),
		"capture": I18n.k("Red cross: that piece goes back to the start."),
		"trail": I18n.k("Red frames: the computer's last move."),
		"risk": I18n.k("Red dots out of 16: the chance of being hit on the next throw."),
		"point": I18n.k("White point on a die: one step."),
		"waiting": I18n.k("Arrow: pieces waiting to start."),
		"finished": I18n.k("Gold check: pieces that have finished."),
		"ornament": I18n.k("Eyes, dots and knots are ornament only."),
	}
	var safe_on: bool = app.safe_middle_on()
	for id: String in MARKS:
		if (id == "safe" and not safe_on) or (id == "trail" and not alone):
			continue
		var line := Ui.row(body, 12)
		line.name = "Key_%s" % id
		var picture := Ui.picture(line, Vector2(48, 48), _paint_mark.bind(id))
		picture.name = "Picture"
		var said := Ui.text(line, lines[id])
		said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		said.size_flags_vertical = Control.SIZE_FILL

	section(I18n.k("Why?"))
	var box := Ui.card(body)
	var reason := Words.reason(app.last_hint())
	why = Ui.text(box, reason if reason != "" else I18n.t("Tap Hint while choosing a piece, then look here."))
	why.name = "Why"
	why.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	section(I18n.k("Check the app dice"))
	DiceSheet.recipe(body)
	var done := Ui.button(body, I18n.k("Back to game"), "primary", 20)
	done.name = "DoneButton"
	done.pressed.connect(close)


## The ivory route on a small board: each square numbered in order, with an arrow from one to
## the next. The other side's squares are left blank; it mirrors the route.
func _route(words: String) -> void:
	var box := Ui.card(body, 6)
	box.get_parent().name = "Route"
	var s := ROUTE_SQUARE
	var small := Control.new()
	small.name = "RouteBoard"
	small.layout_direction = Control.LAYOUT_DIRECTION_LTR
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	small.custom_minimum_size = Vector2(3.0 * s, 8.0 * s)
	small.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	small.accessibility_name = I18n.t(words)
	small.draw.connect(_paint_route.bind(small))
	box.add_child(small)
	for pos in range(1, 15):
		var at := Board.grid_of(0, pos)
		var number := Ui.text(small, str(pos), 18, P.SHELL, true, HORIZONTAL_ALIGNMENT_CENTER)
		number.name = "Step_%d" % pos
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		number.position = Vector2(at.x, at.y) * s
		number.size = Vector2(s, s)
	var said := Ui.text(box, words, 18, P.SHELL, false, HORIZONTAL_ALIGNMENT_CENTER)
	said.name = "RouteWords"


func _paint_route(c: Control) -> void:
	var s := ROUTE_SQUARE
	var centre := func(side: int, pos: int) -> Vector2:
		var g := Board.grid_of(side, pos)
		return (Vector2(g.x, g.y) + Vector2(0.5, 0.5)) * s
	for side in [1, 0]:
		for pos in range(1, 15):
			if side == 1 and pos >= 5 and pos <= 12:
				continue
			var r := Rect2(centre.call(side, pos) - Vector2.ONE * (s / 2.0 - 2.0), Vector2.ONE * (s - 4.0))
			c.draw_rect(r, P.LAPIS if side == 0 else P.LAPIS_DEEP)
			c.draw_rect(r, Color(P.SHELL, 0.7 if side == 0 else 0.25), false, 1.5)
			if side == 0 and Rules.is_rosette(pos):
				for k in 4:
					c.draw_circle(r.position + Vector2(k % 2, k / 2) * (r.size - Vector2(8, 8)) + Vector2(4, 4), 2.6, P.GOLD, true, -1.0, true)
	Art.piece(c, centre.call(0, 0), s * 0.27, 0)
	var home: Vector2 = centre.call(0, 15)
	c.draw_polyline(PackedVector2Array([home + Vector2(-7, -1), home + Vector2(-2, 5), home + Vector2(8, -6)]), P.GOLD, 3.0, true)
	for pos in range(0, 15):
		var from: Vector2 = centre.call(0, pos)
		var to: Vector2 = centre.call(0, pos + 1)
		var dir := (to - from).normalized()
		var tip := (from + to) / 2.0 + dir * 5.0
		var wing := dir.orthogonal() * 6.0
		var arrow := PackedVector2Array([tip - dir * 7.0 + wing, tip, tip - dir * 7.0 - wing])
		c.draw_polyline(arrow, Color(0, 0, 0, 0.8), 5.0, true)
		c.draw_polyline(arrow, P.GOLD, 2.6, true)


func _step(number: int, paint: Callable, words: String) -> void:
	var line := Ui.row(body, 12)
	line.name = "Step%d" % number
	var picture := Ui.picture(line, Vector2(96, 72), paint)
	picture.name = "Picture"
	var said := Ui.text(line, words)
	said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	said.size_flags_vertical = Control.SIZE_FILL


func _paint_throw(c: Control) -> void:
	for i in 4:
		Art.die(c, Vector2(12 + i * 24, 34), 24.0, i % 2 == 0)


func _paint_move(c: Control) -> void:
	Art.square(c, Rect2(2, 16, 42, 42), "eyes", 3)
	Art.square(c, Rect2(52, 16, 42, 42), "dots", 4)
	Art.piece(c, Vector2(23, 37), 15.0, 0)
	Art.ring(c, Vector2(23, 37), 18.0, 2.4)
	Art.piece(c, Vector2(73, 37), 15.0, 0, 0.0, 0.55)
	Art.dashes(c, Vector2(73, 37), 18.0, 2.4)


func _paint_win(c: Control) -> void:
	Art.square(c, Rect2(15, 3, 66, 66), "rosette", 9)


func _paint_mark(c: Control, id: String) -> void:
	var m := c.size / 2.0
	var full := Rect2(Vector2(2, 2), c.size - Vector2(4, 4))
	match id:
		"ivory":
			Art.piece(c, m, 19.0, 0)
		"stone":
			Art.piece(c, m, 19.0, 1)
		"rosette":
			Art.square(c, full, "rosette", 9)
		"safe":
			Art.square(c, full, "rosette", 9)
			Art.safe_ring(c, m, full.size.x)
		"movable":
			Art.piece(c, m, 15.0, 0)
			Art.ring(c, m, 20.0, 3.0)
		"ghost":
			Art.piece(c, m, 16.0, 0, 0.0, 0.55)
			Art.dashes(c, m, 20.0, 2.6)
		"way":
			Art.piece(c, Vector2(11, m.y), 10.0, 0)
			for k in 3:
				c.draw_circle(Vector2(25 + k * 7, m.y), 3.0, P.GOLD, true, -1.0, true)
			Art.dashes(c, Vector2(c.size.x - 6, m.y), 6.0, 2.0)
		"trail":
			Art.square(c, full.grow(-3.0), "dots", 4)
			c.draw_rect(full, P.CARNELIAN_SOFT, false, 3.0)
		"capture":
			Art.piece(c, m + Vector2(-5, -3), 16.0, 1)
			var x := m + Vector2(9, 9)
			c.draw_circle(x, 11.0, P.CARNELIAN, true, -1.0, true)
			c.draw_line(x + Vector2(-5, -5), x + Vector2(5, 5), P.SHELL, 2.6, true)
			c.draw_line(x + Vector2(5, -5), x + Vector2(-5, 5), P.SHELL, 2.6, true)
		"risk":
			for row in 4:
				for col in 4:
					var at := Vector2(9 + col * 10, 9 + row * 10)
					if row == 0:
						c.draw_circle(at, 4.0, P.CARNELIAN_SOFT, true, -1.0, true)
					else:
						c.draw_arc(at, 3.4, 0.0, TAU, 12, P.SHELL_SOFT, 1.3, true)
		"point":
			Art.die(c, m, 40.0, true)
		"waiting":
			Art.piece(c, m + Vector2(0, -6), 13.0, 0)
			c.draw_polyline(PackedVector2Array([Vector2(m.x - 8, 36), Vector2(m.x, 44), Vector2(m.x + 8, 36)]), P.SHELL_SOFT, 2.4, true)
		"finished":
			Art.piece(c, m + Vector2(0, -6), 13.0, 0)
			c.draw_polyline(PackedVector2Array([Vector2(m.x - 7, 38), Vector2(m.x - 2, 44), Vector2(m.x + 8, 33)]), P.GOLD, 2.8, true)
		"ornament":
			Art.square(c, full, "eyes", 5)
