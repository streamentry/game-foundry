extends Control
## One board cell. Draws the road cell, the roundabout ring under the tile, the
## tile body, a drawn axis glyph and two text labels. The blocked cue is a thick
## alert outline plus a band with the word, so it never relies on color alone.
const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const INSET: float = 4.0
const RADIUS: int = 12
## Glyph geometry. Every axis and override glyph stays inside the tile body with
## at least GLYPH_PAD px on each side (see glyph_extent). The name starts below it.
const GLYPH_Y: float = 14.5
const GLYPH_PAD: float = 4.0
const H_HALF: float = 13.0
const V_HALF: float = 4.5
## With names hidden (above 100% text) the glyph has the space between the corner
## tier and the bottom band, so it can be larger and easier to read.
const PLAIN_GLYPH_Y: float = 27.0
const PLAIN_V_HALF: float = 14.0
const HEAD_LEN: float = 4.0
const HEAD_ANGLE: float = 0.6
const STROKE: float = 2.5
const OCTA_R: float = 6.0
const NAME_TOP: float = 21.0
## Height of the bottom band that holds the tier or the stuck word. At 100% text
## the names need the room above it, so the band is shorter; with names hidden
## (above 100%) the band grows so a 24 px line is not cut off.
const BAND_NAMED: float = 26.0
const BAND_PLAIN: float = 34.0
## The new-vehicle ring sits just outside the tile body, RING_WIDTH px thick.
const RING_OUTSET: float = 3.0
const RING_WIDTH: int = 3

var tile: Variant = null
var roundabout: bool = false
var blocked: bool = false
var _name: Label
var _tier: Label
## The tier number, shown in the top-left corner while the blocked cue is on, so
## the band can say BLOCKED without losing the tier.
var _corner: Label
var _body: StyleBoxFlat
var _cue: Tween
## Gold ring for the first arrival of a tier (see flash_milestone).
var _ring: StyleBoxFlat
var _ring_cue: Tween
var milestone: bool = false
## The spoken name without the blocked word; main.gd sets it on each render.
var _spoken: String = ""
## Names are drawn at 100% text only. A seven-letter name cannot fit the 84 px
## cell at larger text, so above 100% the tile shows its tier and glyph, and the
## full name stays in the spoken name.
var names_shown: bool = true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_body = StyleBoxFlat.new()
	_body.set_corner_radius_all(RADIUS)
	_ring = StyleBoxFlat.new()
	_ring.draw_center = false
	_ring.border_color = Palette.ACCENT
	_ring.set_border_width_all(RING_WIDTH)
	_ring.set_corner_radius_all(RADIUS + int(RING_OUTSET))
	_name = _make_label()
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name.offset_left = INSET + 2.0
	_name.offset_right = -(INSET + 2.0)
	_name.offset_top = NAME_TOP
	_name.offset_bottom = -(BAND_NAMED + 1.0)
	_name.add_theme_constant_override("line_spacing", -6)
	_name.clip_text = true
	_name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_name)
	_corner = _make_label()
	_corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_corner.autowrap_mode = TextServer.AUTOWRAP_OFF
	_corner.offset_left = INSET + 4.0
	_corner.offset_top = INSET + 2.0
	_corner.offset_right = INSET + 28.0
	_corner.offset_bottom = INSET + 26.0
	add_child(_corner)
	_tier = _make_label()
	_tier.anchor_left = 0.0
	_tier.anchor_right = 1.0
	_tier.anchor_top = 1.0
	_tier.anchor_bottom = 1.0
	_tier.offset_left = INSET
	_tier.offset_right = -INSET
	_tier.offset_top = -BAND_NAMED
	_tier.offset_bottom = -2.0
	_tier.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_tier)


func show_tile(next_tile: Variant, is_roundabout: bool) -> void:
	tile = next_tile
	roundabout = is_roundabout
	blocked = false
	_refresh_labels()
	_sync_spoken()
	queue_redraw()


## Sets the spoken name for the current state. The blocked word is added here,
## so the name follows the cue on and off.
func set_spoken(text: String) -> void:
	_spoken = text
	_sync_spoken()


func _sync_spoken() -> void:
	accessibility_name = _spoken + (", blocked" if blocked else "") + (", new vehicle" if milestone else "")


func is_milestone_on() -> bool:
	return milestone


func set_names_shown(on: bool) -> void:
	names_shown = on
	_tier.offset_top = -_band()
	queue_redraw()
	_refresh_labels()


func _band() -> float:
	return BAND_NAMED if names_shown else BAND_PLAIN


## Shows the refused-move cue. still=true (reduced motion) keeps the cue static.
func flash_blocked(seconds: float, still: bool) -> void:
	if tile == null or not is_inside_tree():
		return
	if _cue != null and _cue.is_valid():
		_cue.kill()
	blocked = true
	_refresh_labels()
	_sync_spoken()
	queue_redraw()
	if not still:
		offset_transform_position = Vector2(6.0, 0.0)
		var nudge := create_tween()
		nudge.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.25) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_cue = create_tween()
	_cue.tween_interval(seconds)
	_cue.tween_callback(_clear_cue)


## Gold ring for the first arrival of a tier. Same timing as flash_blocked: it clears
## after `seconds`. still=true (reduced motion) skips the small nudge; the ring stays static.
func flash_milestone(seconds: float, still: bool) -> void:
	if tile == null or not is_inside_tree():
		return
	if _ring_cue != null and _ring_cue.is_valid():
		_ring_cue.kill()
	milestone = true
	_sync_spoken()
	queue_redraw()
	if not still:
		offset_transform_position = Vector2(0.0, -4.0)
		var nudge := create_tween()
		nudge.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.25) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_ring_cue = create_tween()
	_ring_cue.tween_interval(seconds)
	_ring_cue.tween_callback(_clear_milestone)


func _clear_milestone() -> void:
	milestone = false
	_sync_spoken()
	queue_redraw()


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
	_sync_spoken()
	queue_redraw()


func _make_label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.set_meta("base_font", 16)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Palette.DARK_INK)
	return label


func _refresh_labels() -> void:
	var ink: Color = Palette.DARK_INK
	if tile == null:
		_name.text = ""
		_tier.text = ""
	elif blocked:
		_name.text = _title() if names_shown else ""
		_tier.text = "BLOCKED" if names_shown else "Stuck"
	elif tile["kind"] == "override":
		_name.text = "Override" if names_shown else ""
		_tier.text = "Wall"
		ink = Palette.INK
	else:
		_name.text = _title() if names_shown else ""
		_tier.text = "Tier %d" % int(tile["tier"])
	_name.add_theme_color_override("font_color", ink)
	_tier.add_theme_color_override("font_color", Palette.DARK_INK if blocked or ink == Palette.DARK_INK else ink)
	_corner.text = str(int(tile["tier"])) if (blocked and tile != null and tile["kind"] == "vehicle") else ""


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
		_draw_stop(Vector2(size.x * 0.5, glyph_y(names_shown)), Palette.ACCENT)
	else:
		_draw_axis(str(tile["axis"]), Vector2(size.x * 0.5, glyph_y(names_shown)), Palette.DARK_INK, v_half(names_shown))
	if blocked:
		draw_rect(body, Palette.ALERT, false, 3.0)
		var band: float = _band()
		draw_rect(Rect2(Vector2(INSET, size.y - band), Vector2(body.size.x, band - INSET)), Palette.ALERT)
	if milestone:
		draw_style_box(_ring, body.grow(RING_OUTSET))


## Axis glyph: H is a double-headed horizontal arrow, V vertical, F both crossed.
func _draw_axis(axis: String, c: Vector2, ink: Color, vertical_half: float) -> void:
	if axis == "H" or axis == "F":
		_double(c + Vector2(-H_HALF, 0.0), c + Vector2(H_HALF, 0.0), ink)
	if axis == "V" or axis == "F":
		_double(c + Vector2(0.0, -vertical_half), c + Vector2(0.0, vertical_half), ink)


static func glyph_y(named: bool) -> float:
	return GLYPH_Y if named else PLAIN_GLYPH_Y


static func v_half(named: bool) -> float:
	return V_HALF if named else PLAIN_V_HALF


static func band_px(named: bool) -> float:
	return BAND_NAMED if named else BAND_PLAIN


func _double(a: Vector2, b: Vector2, ink: Color) -> void:
	draw_line(a, b, ink, STROKE)
	_head(a, (b - a).normalized(), ink)
	_head(b, (a - b).normalized(), ink)


func _head(tip: Vector2, dir: Vector2, ink: Color) -> void:
	draw_line(tip, tip + dir.rotated(HEAD_ANGLE) * HEAD_LEN, ink, STROKE)
	draw_line(tip, tip + dir.rotated(-HEAD_ANGLE) * HEAD_LEN, ink, STROKE)


## Override glyph: a solid octagon, the wall that a vehicle uses up.
func _draw_stop(c: Vector2, ink: Color) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * OCTA_R)
	draw_colored_polygon(pts, ink)


## Ink extent of a glyph, as a rect around its centre in a cell of width `cell`.
## Used by the tests to prove the glyph sits inside the tile with GLYPH_PAD px.
static func glyph_extent(glyph: String, cell: float, named: bool = true) -> Rect2:
	var c := Vector2(cell * 0.5, glyph_y(named))
	var half_x: float = 0.0
	var half_y: float = 0.0
	if glyph == "override":
		half_x = OCTA_R
		half_y = OCTA_R
	else:
		# Heads point back toward the centre, so their reach across the axis is the
		# only extent beyond the shaft tips.
		var head_reach: float = HEAD_LEN * sin(HEAD_ANGLE) + STROKE * 0.5
		if glyph == "H" or glyph == "F":
			half_x = maxf(half_x, H_HALF + STROKE * 0.5)
			half_y = maxf(half_y, head_reach)
		if glyph == "V" or glyph == "F":
			half_x = maxf(half_x, head_reach)
			half_y = maxf(half_y, v_half(named) + STROKE * 0.5)
	return Rect2(c - Vector2(half_x, half_y), Vector2(half_x * 2.0, half_y * 2.0))


## True when the glyph's ink sits at least GLYPH_PAD inside the tile body.
## Named tiles: the glyph stays above the name. Unnamed: it stays above the band.
static func glyph_fits(glyph: String, cell: float, named: bool = true) -> bool:
	var r: Rect2 = glyph_extent(glyph, cell, named)
	var lo: float = INSET + GLYPH_PAD
	var hi_x: float = cell - INSET - GLYPH_PAD
	var hi_y: float = NAME_TOP if named else cell - band_px(false) - GLYPH_PAD
	return r.position.x >= lo and r.position.y >= lo and r.end.x <= hi_x and r.end.y <= hi_y
