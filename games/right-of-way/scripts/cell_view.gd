extends Control
## One board cell. Draws the road cell, the roundabout ring under the tile, the
## tile body, a drawn axis glyph and two text labels. The blocked cue is a thick
## alert outline plus a BLOCKED band, so it never relies on color alone.
const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const INSET: float = 4.0
const RADIUS: int = 12
const GLYPH_Y: float = 11.0

var tile: Variant = null
var roundabout: bool = false
var blocked: bool = false
var _name: Label
var _tier: Label
var _body: StyleBoxFlat
var _cue: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_body = StyleBoxFlat.new()
	_body.set_corner_radius_all(RADIUS)
	_name = _make_label()
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name.offset_left = INSET + 2.0
	_name.offset_right = -(INSET + 2.0)
	_name.offset_top = 20.0
	_name.offset_bottom = -27.0
	_name.add_theme_constant_override("line_spacing", -6)
	_name.clip_text = true
	_name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_name)
	_tier = _make_label()
	_tier.anchor_left = 0.0
	_tier.anchor_right = 1.0
	_tier.anchor_top = 1.0
	_tier.anchor_bottom = 1.0
	_tier.offset_left = INSET
	_tier.offset_right = -INSET
	_tier.offset_top = -26.0
	_tier.offset_bottom = -2.0
	_tier.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_tier)


func show_tile(next_tile: Variant, is_roundabout: bool) -> void:
	tile = next_tile
	roundabout = is_roundabout
	blocked = false
	_refresh_labels()
	queue_redraw()


## Shows the refused-move cue. still=true (reduced motion) keeps the cue static.
func flash_blocked(seconds: float, still: bool) -> void:
	if tile == null or not is_inside_tree():
		return
	if _cue != null and _cue.is_valid():
		_cue.kill()
	blocked = true
	_refresh_labels()
	queue_redraw()
	if not still:
		offset_transform_position = Vector2(6.0, 0.0)
		var nudge := create_tween()
		nudge.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.25) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_cue = create_tween()
	_cue.tween_interval(seconds)
	_cue.tween_callback(_clear_cue)


## Arrival pop after a spawn or merge. still=true applies the final scale at once.
func pop_in(still: bool) -> void:
	offset_transform_scale = Vector2.ONE
	if still or not is_inside_tree():
		return
	offset_transform_scale = Vector2(1.12, 1.12)
	var tw := create_tween()
	tw.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _clear_cue() -> void:
	blocked = false
	_refresh_labels()
	queue_redraw()


func _make_label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Palette.DARK_INK)
	return label


func _refresh_labels() -> void:
	var ink: Color = Palette.DARK_INK
	if tile == null:
		_name.text = ""
		_tier.text = ""
	elif blocked:
		_name.text = _title()
		_tier.text = "BLOCKED"
	elif tile["kind"] == "override":
		_name.text = "Override"
		_tier.text = "Wall"
		ink = Palette.INK
	else:
		_name.text = _title()
		_tier.text = "Tier %d" % int(tile["tier"])
	_name.add_theme_color_override("font_color", ink)
	_tier.add_theme_color_override("font_color", Palette.DARK_INK if blocked or ink == Palette.DARK_INK else ink)


func _title() -> String:
	if tile["kind"] == "override":
		return "Override"
	return Rules.name_of(int(tile["tier"]))


func _fill() -> Color:
	if tile["kind"] == "override":
		return Palette.OVERRIDE_FILL
	return Palette.TIER_FILL[clampi(int(tile["tier"]), 1, Rules.TIER_MAX) - 1]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.ROAD_CELL)
	var mid: Vector2 = size * 0.5
	var ring_r: float = size.x * 0.5 - 2.0
	if roundabout:
		draw_circle(mid, ring_r, Color(Palette.RING, 0.22))
		draw_arc(mid, ring_r, 0.0, TAU, 64, Palette.RING, 3.0)
	if tile == null:
		return
	var body := Rect2(Vector2(INSET, INSET), size - Vector2(INSET, INSET) * 2.0)
	_body.bg_color = _fill()
	draw_style_box(_body, body)
	if tile["kind"] == "override":
		_draw_stop(Vector2(size.x * 0.5, GLYPH_Y), Palette.ACCENT)
	else:
		_draw_axis(str(tile["axis"]), Vector2(size.x * 0.5, GLYPH_Y), Palette.DARK_INK)
	if blocked:
		draw_rect(body, Palette.ALERT, false, 3.0)
		draw_rect(Rect2(Vector2(INSET, size.y - 26.0), Vector2(body.size.x, 22.0)), Palette.ALERT)


## Axis glyph: H is a double-headed horizontal arrow, V vertical, F both crossed.
func _draw_axis(axis: String, c: Vector2, ink: Color) -> void:
	if axis == "H" or axis == "F":
		_double(c + Vector2(-13.0, 0.0), c + Vector2(13.0, 0.0), ink)
	if axis == "V" or axis == "F":
		_double(c + Vector2(0.0, -9.0), c + Vector2(0.0, 9.0), ink)


func _double(a: Vector2, b: Vector2, ink: Color) -> void:
	draw_line(a, b, ink, 2.5)
	_head(a, (b - a).normalized(), ink)
	_head(b, (a - b).normalized(), ink)


func _head(tip: Vector2, dir: Vector2, ink: Color) -> void:
	draw_line(tip, tip + dir.rotated(0.6) * 6.0, ink, 2.5)
	draw_line(tip, tip + dir.rotated(-0.6) * 6.0, ink, 2.5)


## Override glyph: a solid octagon, the wall that a vehicle uses up.
func _draw_stop(c: Vector2, ink: Color) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * 9.0)
	draw_colored_polygon(pts, ink)
