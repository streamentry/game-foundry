extends PanelContainer
## One numbered cell in the Good Eye journey strip. The level state is drawn as a shape, not a
## text glyph, so it reads the same with no colour and no font fallback:
##   current = solid accent pill behind the number
##   passed  = outlined box with a check badge at the corner
##   open    = outlined box with the number
##   locked  = bare number in muted ink (no box)

const INK := Color("#223D35")
const ACCENT := Color("#24786D")
const PAPER := Color("#F8F6EF")
const MUTED := Color("#52675E")
const WHITE := Color("#FFFFFF")

const CELL_HEIGHT := 36.0

var _mark: String = "open"
var _number: Label
var _badge: Control


func _init() -> void:
	# Width is shared out by the strip (ten cells fill one row at 375 pt); only the height is fixed.
	custom_minimum_size = Vector2(0, CELL_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number = Label.new()
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.autowrap_mode = TextServer.AUTOWRAP_OFF
	_number.add_theme_font_size_override("font_size", 16)
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_number)
	# The badge is its own child so it draws above the panel box, not under it.
	_badge = Control.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	_badge.draw.connect(_draw_check_badge)
	add_child(_badge)


## Sets the level number, its state ("passed", "current", "open", or anything else for locked) and
## the screen-reader name. Every state also has its own box or badge, so colour is not the signal.
func set_level(number: int, mark: String, accessibility: String) -> void:
	_mark = mark
	_number.text = str(number)
	accessibility_name = accessibility
	var text_color: Color = MUTED
	match mark:
		"current":
			text_color = WHITE
		"passed", "open":
			text_color = INK
	_number.add_theme_color_override("font_color", text_color)
	_number.add_theme_color_override("font_focus_color", text_color)
	_number.add_theme_color_override("font_hover_pressed_color", text_color)
	add_theme_stylebox_override("panel", _box_for(mark))
	_badge.visible = mark == "passed"
	_badge.queue_redraw()


func _box_for(mark: String) -> StyleBox:
	if mark == "locked":
		return StyleBoxEmpty.new()
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(int(CELL_HEIGHT / 2.0))
	if mark == "current":
		style.bg_color = ACCENT
	else:
		style.bg_color = PAPER
		style.border_color = INK
		style.set_border_width_all(2)
	return style


## A small filled disc with a white check, drawn at the top-right corner of a passed cell.
func _draw_check_badge() -> void:
	var centre := Vector2(_badge.size.x - 7.0, 7.0)
	_badge.draw_circle(centre, 7.0, INK)
	_badge.draw_polyline(PackedVector2Array([
		centre + Vector2(-3.5, 0.0),
		centre + Vector2(-1.0, 2.5),
		centre + Vector2(3.5, -2.5),
	]), WHITE, 2.0, true)
