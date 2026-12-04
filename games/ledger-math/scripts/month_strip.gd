extends Control
## One square per day of a month, in rows of seven. A LEDGER tick marks each day whose
## today's page balanced; today is outlined in NAVY. Day numbers appear only when the
## squares can hold 16 px text. Set the vars, then call refresh().
const P = preload("res://scripts/palette.gd")

const COLUMNS := 7
const GAP := 6.0
const SQUARE_MAX := 36.0
const DEFAULT_SQUARE := 36.0
const NUMBER_MIN_SQUARE := 30.0
const NUMBER_PX := 16

var days_in := 30
var ticked: Array = []
var today := 1
var font: Font


func _ready() -> void:
	resized.connect(refresh)
	refresh()


## Sizes the strip to its rows at the current width, then redraws.
func refresh() -> void:
	var rows := _rows()
	custom_minimum_size.y = rows * _square() + maxi(rows - 1, 0) * GAP
	queue_redraw()


func _rows() -> int:
	return int(ceil(days_in / float(COLUMNS)))


func _square() -> float:
	var w := size.x
	if w <= 0.0:
		return DEFAULT_SQUARE
	return clampf((w - GAP * (COLUMNS - 1)) / COLUMNS, 0.0, SQUARE_MAX)


func _draw() -> void:
	var sq := _square()
	var f: Font = font if font != null else ThemeDB.fallback_font
	for i in days_in:
		var day := i + 1
		var origin := Vector2((i % COLUMNS) * (sq + GAP), (i / COLUMNS) * (sq + GAP))
		var rect := Rect2(origin, Vector2(sq, sq))
		draw_rect(rect, P.SHEET)
		draw_rect(rect, P.RULE, false, 1.5)
		if ticked.has(day):
			_draw_tick(rect)
		if day == today:
			draw_rect(rect.grow(-1.25), P.NAVY, false, 2.5)
		if sq >= NUMBER_MIN_SQUARE:
			draw_string(f, origin + Vector2(4, 18), str(day), HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_PX, P.GREY_INK)


func _draw_tick(rect: Rect2) -> void:
	var p := rect.position
	var s := rect.size.x
	var pts := PackedVector2Array([
		p + Vector2(s * 0.40, s * 0.56),
		p + Vector2(s * 0.56, s * 0.74),
		p + Vector2(s * 0.86, s * 0.36),
	])
	draw_polyline(pts, P.LEDGER, 2.5)
