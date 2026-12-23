extends Button
## One of the three mode tabs: a small drawn sign of the mode, then its name. The open mode has a
## filled tab and a bar under it. The sign is left out when a long translation needs the room.

const Icons = preload("res://scripts/icons.gd")
const P = preload("res://scripts/palette.gd")

var kind := ""
var open := false
var icon_font: Font = null
var signed := false
const SIDE := 22.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		fit()


func _text_width() -> float:
	return get_theme_font("font").get_string_size(atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x


## Makes room for the sign beside the name when both fit.
func fit() -> void:
	signed = _text_width() + SIDE + 20.0 <= size.x
	for look in ["normal", "hover", "pressed"]:
		var box := get_theme_stylebox(look)
		if box is StyleBoxFlat:
			box.content_margin_left = SIDE + 11.0 if signed else 4.0
	queue_redraw()


func _draw() -> void:
	var ink := P.ON_VIOLET if open else P.INK
	if signed:
		var x := (size.x - _text_width() - SIDE - 7.0) / 2.0
		Icons.draw(self, "tab_" + kind, Rect2(Vector2(x, (size.y - SIDE) / 2.0), Vector2(SIDE, SIDE)), icon_font, ink, ink)
	if open:
		draw_rect(Rect2(Vector2(size.x * 0.3, size.y - 7.0), Vector2(size.x * 0.4, 3.0)), P.HILITE)
