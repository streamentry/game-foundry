extends Button
## A tool key with a drawn icon above a plain label. `lit` adds a filled dot so the
## on state of a toggle (Notes) is a shape, not only a colour.
## The label never sets the key's width (four keys share one row in every language): when a
## translated word is wider than the key, the label steps down toward the 16 px floor instead.

const Icons = preload("res://scripts/icons.gd")
const P = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")

var kind := ""
var icon_font: Font = null
var icon_ink: Color = P.INK
var icon_accent: Color = P.VIOLET
var lit := false:
	set(v):
		lit = v
		queue_redraw()


const FLOOR_PX := 16
const SIDE_PAD := 6.0


func _ready() -> void:
	clip_text = true
	resized.connect(fit_label)


func _notification(what: int) -> void:
	# Larger text and language changes reset the size; fit again once the new size is set.
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED:
		fit_label.call_deferred()


## Shrinks the label one pixel at a time until it fits the key, never below FLOOR_PX.
func fit_label() -> void:
	var font := get_theme_font("font")
	if font == null or text == "" or size.x <= 0.0:
		return
	# Start from the size Display wants (base, or a quarter larger with Larger text).
	var px := get_theme_font_size("font_size")
	if has_meta(&"_display_px"):
		var base := int(get_meta(&"_display_px"))
		px = int(round(base * Display.LARGE_SCALE)) if Display.large_text else base
	var room := size.x - SIDE_PAD * 2.0
	while px > FLOOR_PX and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	if px != get_theme_font_size("font_size"):
		add_theme_font_size_override("font_size", px)


func _draw() -> void:
	var u := 26.0
	var box := Rect2(Vector2((size.x - u) / 2.0, 3.0), Vector2(u, u))
	var ink := icon_ink if not disabled else icon_ink.lerp(P.PAPER_DEEP, 0.55)
	Icons.draw(self, kind, box, icon_font, ink, icon_accent)
	if lit:
		draw_circle(Vector2(size.x - 11.0, 11.0), 5.0, icon_accent if not has_theme_color_override("font_pressed_color") else icon_ink)
