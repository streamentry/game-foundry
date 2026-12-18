extends Button
## A button with a drawn icon above a short label (or an icon alone). The icon is a vector from
## icons.gd; the label is the button's own text, so scaling, contrast and accessibility all apply.

## The label never sets the key's width (four keys share one row in every language): when a
## translated word is wider than the key, the label steps down toward the 16 px floor instead.
## Adapted from games/killer-sudoku-table/scripts/tool_button.gd.

const Icons = preload("res://scripts/icons.gd")
const Display = preload("res://scripts/kit/display.gd")
const FLOOR_PX := 16
const SIDE_PAD := 4.0

var icon_kind := "":
	set(v):
		icon_kind = v
		queue_redraw()
var icon_ink := Color("#1E2A38"):
	set(v):
		icon_ink = v
		queue_redraw()
var icon_accent := Color("#D9532B"):
	set(v):
		icon_accent = v
		queue_redraw()
var icon_px := 24.0
## Shrink the label to fit (tool keys); off for icon-only or free-width buttons.
var fit := false


func _ready() -> void:
	if fit:
		clip_text = true
		resized.connect(fit_label)


func _notification(what: int) -> void:
	# Larger text and language changes reset the size; fit again once the new size is set.
	if fit and (what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED):
		fit_label.call_deferred()


## Shrinks the label one pixel at a time until it fits the key, never below FLOOR_PX.
func fit_label() -> void:
	var font := get_theme_font("font")
	if font == null or text == "" or size.x <= 0.0:
		return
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
	if icon_kind == "":
		return
	var px := minf(icon_px, size.y - 8.0)
	var top := 4.0 if text != "" else (size.y - px) / 2.0
	var rect := Rect2(Vector2((size.x - px) / 2.0, top), Vector2(px, px))
	var ink := icon_ink if not disabled else icon_ink.lerp(Color("#E8DCBF"), 0.55)
	Icons.draw(self, icon_kind, rect, ink, icon_accent if not disabled else icon_accent.lerp(Color("#E8DCBF"), 0.55))
