extends Control
## Hand and Foot: what you still need before you may go out, as three drawn marks. The foot
## (a face-down card), a clean canasta (filled crown) and a dirty canasta (outlined crown).
## A finished one carries a check in a filled disc; an open one an empty ring, so the state
## is a shape and never colour alone. Mouse-transparent; the accessible name says it in words.

const Tile = preload("res://scripts/meld_tile.gd")
const SLOT_W := 52.0
const WIDTH := SLOT_W * 3.0

var host = null
var done: Array = [false, false, false]


func _init(h) -> void:
	host = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_state(foot: bool, clean: bool, dirty: bool) -> void:
	done = [foot, clean, dirty]
	accessibility_name = "To go out: %s, %s, %s" % [
		"foot picked up" if foot else "pick up your foot",
		"clean canasta made" if clean else "make a clean canasta",
		"dirty canasta made" if dirty else "make a dirty canasta"]
	queue_redraw()


func _draw() -> void:
	for i in 3:
		var x := i * SLOT_W
		var c := Vector2(x + 14.0, size.y / 2.0)
		if i == 0:
			_foot(c)
		else:
			Tile.draw_crown(self, c, 11.0, i == 1, host.BRASS, host.BRASS)
		_check(Vector2(x + 37.0, size.y / 2.0), done[i])


## The foot: the card back used on the table, small, with its cream edge.
func _foot(c: Vector2) -> void:
	var r := Rect2(c - Vector2(10, 14), Vector2(20, 28))
	var sb := StyleBoxFlat.new()
	sb.bg_color = host.CARD_BACK
	sb.border_color = host.CREAM
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	draw_style_box(sb, r)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 0), c + Vector2(0, 7), c + Vector2(-5, 0)]), host.BRASS)


func _check(c: Vector2, ok: bool) -> void:
	if not ok:
		draw_arc(c, 8.0, 0.0, TAU, 24, host.ON_FELT, 2.0, true)
		return
	draw_circle(c, 9.0, host.BRASS)
	draw_polyline(PackedVector2Array([c + Vector2(-4.5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), host.INK, 2.6, true)
