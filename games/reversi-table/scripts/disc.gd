extends Control
## One square's disc and its marks, drawn in code from palette tokens. A disc is two-faced: the top
## face in its own colour, a thin rim (about 8% of the square) in the other side's colour below it,
## a soft shadow and a faint light arc on the upper left. An Ink disc has a BONE outer ring and a
## centre dimple; a Bone disc is plain. The legal-move dot, the LAMP last-move ring, the PERSIMMON
## hint ring, the corner tick, the replay number and the to-move pointer are drawn here too, so no
## state rests on colour alone. The square's Button takes taps; this view ignores the mouse.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const T = preload("res://scripts/i18n.gd")
const FLIP_HALF := 0.08
const NUMBER_PX := 16
const RIM := 0.08

var value: int = 0
var legal: bool = false
var last: bool = false
var hint: bool = false
## Inward direction of a corner cell (zero for every other cell): draws the LAMP tick.
var corner: Vector2 = Vector2.ZERO
## Replay order (1, 2, 3...) of a move in the turn being replayed; 0 draws nothing.
var number: int = 0
var _tw: Tween = null
static var _font: Font = null

## The to-move pointer beside a plaque's disc: a LAMP triangle that points at the disc.
class Pointer extends Control:
	const P = preload("res://scripts/palette.gd")
	var on: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_on(v: bool) -> void:
		if v != on:
			on = v
			queue_redraw()

	func _draw() -> void:
		if not on:
			return
		var w := size.x
		var h := size.y
		# The row is mirrored in Arabic and Hebrew, so the pointer turns towards the disc.
		var rtl: bool = get_parent() is Control and (get_parent() as Control).is_layout_rtl()
		var base := w if rtl else 0.0
		draw_colored_polygon(PackedVector2Array([Vector2(base, 0), Vector2(w - base, h * 0.5), Vector2(base, h)]), P.LAMP)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)

func set_marks(is_legal: bool, is_last: bool, is_hint: bool) -> void:
	if is_legal == legal and is_last == last and is_hint == hint:
		return
	legal = is_legal
	last = is_last
	hint = is_hint
	queue_redraw()

func set_number(n: int) -> void:
	if n != number:
		number = n
		queue_redraw()


## Sets the disc at once and cancels any flip in progress.
func snap(v: int) -> void:
	_kill()
	offset_transform_scale = Vector2.ONE
	if v != value:
		value = v
		queue_redraw()


## Squashes the disc to a line, swaps the colour at the midpoint, and springs back.
func flip_to(v: int, half: float) -> void:
	_kill()
	_tw = create_tween()
	_tw.tween_property(self, "offset_transform_scale:x", 0.0, half)
	_tw.tween_callback(_apply.bind(v))
	_tw.tween_property(self, "offset_transform_scale:x", 1.0, half)

func _apply(v: int) -> void:
	value = v
	queue_redraw()

func _kill() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = null

func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		return
	var c := size * 0.5
	var r := s * 0.36
	if corner != Vector2.ZERO:
		_corner_tick(s)
	if value != 0:
		_disc(c, r, s)
	elif legal:
		draw_circle(c, s * 0.08, P.BONE)
		draw_arc(c, s * 0.2, 0.0, TAU, 32, P.BONE, 2.0, true)
	if hint:
		draw_arc(c, s * 0.44, 0.0, TAU, 40, P.BONE, 1.0, true)
		draw_arc(c, s * 0.42, 0.0, TAU, 40, P.PERSIMMON, 4.0, true)
	if last:
		draw_arc(c, r + s * 0.08, 0.0, TAU, 40, P.LAMP, 3.0, true)
	if number > 0:
		_number(s)

## Top face over a rim in the other colour, with a soft shadow below and a faint arc upper left.
func _disc(c: Vector2, r: float, s: float) -> void:
	var rim := s * RIM
	var face: Color = P.INK if value == 1 else P.BONE
	var under: Color = P.BONE if value == 1 else P.INK
	draw_circle(c + Vector2(0, rim + s * 0.03), r + 2.0, Color(P.SHADOW, 0.5))
	draw_circle(c + Vector2(0, rim), r, under)
	draw_circle(c, r, face)
	if value == 1:
		draw_arc(c, r * 0.8, PI * 1.1, PI * 1.45, 16, Color(P.BONE, 0.12), 2.0, true)
		draw_arc(c, r - 1.0, 0.0, TAU, 48, P.BONE, 2.0, true)
		draw_circle(c, r * 0.2, P.INK_DIMPLE)

## The replay number on a dark plate, in the corner away from any corner tick.
func _number(s: float) -> void:
	var plate := maxf(22.0, s * 0.5)
	var right := corner == Vector2(1, 1)
	var bottom := right
	var o := Vector2(s - plate - 2.0 if right else 2.0, s - plate - 2.0 if bottom else 2.0)
	draw_rect(Rect2(o, Vector2(plate, plate)), P.WALNUT_DEEP)
	var text := str(number)
	var f := _number_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_PX).x
	draw_string(f, o + Vector2((plate - w) * 0.5, plate * 0.5 + NUMBER_PX * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_PX, P.LAMP)

static func _number_font() -> Font:
	if _font == null:
		_font = load(P.FONT_UI_BOLD)
	return _font

func _corner_tick(s: float) -> void:
	var origin := Vector2(0.0 if corner.x > 0.0 else s, 0.0 if corner.y > 0.0 else s)
	var leg := s * 0.24
	var pts := PackedVector2Array([origin, origin + Vector2(corner.x * leg, 0.0), origin + Vector2(0.0, corner.y * leg)])
	draw_colored_polygon(pts, P.LAMP)


## One player's plaque for the top row: pointer, disc, name line, sub line and the disc count.
## Returns the parts by name; fill_plaque() sets them.
static func make_plaque(row_parent: Node, f_ui: Font, f_ui_bold: Font, f_display: Font) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	var ptr := Pointer.new()
	ptr.custom_minimum_size = Vector2(8, 14)
	ptr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ptr.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_child(ptr)
	var disc = load("res://scripts/disc.gd").new()
	disc.custom_minimum_size = Vector2(26, 26)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(disc)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 0)
	row.add_child(left)
	var title := Look.label(left, "", f_ui_bold, 18, P.BONE, HORIZONTAL_ALIGNMENT_LEFT, false)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var sub := Look.label(left, "", f_ui, 16, P.SMOKE, HORIZONTAL_ALIGNMENT_LEFT, false)
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var count := Look.label(row, "", f_display, 24, P.LAMP, HORIZONTAL_ALIGNMENT_RIGHT, false)
	count.size_flags_horizontal = Control.SIZE_SHRINK_END
	return {"panel": panel, "pointer": ptr, "disc": disc, "title": title, "sub": sub, "count": count}


## Sets a plaque: name, sub line (tall screens only), count, disc, and the LAMP edge and pointer when
## `turn` (the side to move).
static func fill_plaque(p: Dictionary, name: String, sub: String, count: int, side: int, turn: bool, show_sub: bool) -> void:
	(p["title"] as Label).text = name
	var s: Label = p["sub"]
	s.text = sub
	s.visible = show_sub
	(p["count"] as Label).text = str(count)
	var panel: PanelContainer = p["panel"]
	panel.accessibility_name = T.t("%s: %d discs") % [name, count] + (". " + T.t(P.TURN) % name if turn else "")
	panel.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 16,
		P.LAMP if turn else P.EDGE, 2, P.SHADOW, 10, Vector2(0, 4), Vector4(10, 8, 10, 8)))
	(p["pointer"] as Pointer).set_on(turn)
	p["disc"].snap(side)
