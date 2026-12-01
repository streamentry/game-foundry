extends Button
## Vendored from shared/parlor-kit — parlor-kit v1 (2026-12-01). Edit there, then run tools/sync_parlor_kit.py.
## A drawn die that is still a real Button. Pips are drawn (no font dependency) and the
## value is also exposed as text for screen readers. `held` = set aside (raised, ringed).
##
##   const DieFace = preload("res://scripts/kit/die_face.gd")
##   var d := DieFace.new(); d.setup(5, look); d.held = true; d.tumble(final_value)
##
## `look` keys: face, pip, edge, held_ring, scoring (Color tint when it scores), radius.

const PIPS := {
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.27, 0.27), Vector2(0.73, 0.73)],
	3: [Vector2(0.27, 0.27), Vector2(0.5, 0.5), Vector2(0.73, 0.73)],
	4: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	5: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.5, 0.5), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	6: [Vector2(0.27, 0.25), Vector2(0.73, 0.25), Vector2(0.27, 0.5), Vector2(0.73, 0.5), Vector2(0.27, 0.75), Vector2(0.73, 0.75)],
}
const NAMES := ["", "one", "two", "three", "four", "five", "six"]

var value := 1
var look: Dictionary = {}
var held := false:
	set(v):
		held = v
		_update_name()
		queue_redraw()
var scoring := false:
	set(v):
		scoring = v
		queue_redraw()
var reduced_motion := false
var _spin := 0.0


func setup(v: int, l: Dictionary = {}) -> void:
	value = clampi(v, 1, 6)
	look = l
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(76, 76)
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	_update_name()
	queue_redraw()


func set_value(v: int) -> void:
	value = clampi(v, 1, 6)
	_update_name()
	queue_redraw()


func _update_name() -> void:
	accessibility_name = "Die showing %s%s" % [NAMES[value], ", set aside" if held else ""]
	tooltip_text = accessibility_name


## Visual-only tumble: flickers through faces, then lands on `final`. State is set
## immediately by the caller; this never delays game logic. Returns the tween (or null).
func tumble(final: int, duration := 0.55, delay := 0.0) -> Tween:
	set_value(final)
	if reduced_motion or not is_inside_tree():
		return null
	var faces: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = get_instance_id() + final
	for i in 6:
		faces.append(rng.randi_range(1, 6))
	faces.append(final)
	var tw := create_tween()
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	tw.tween_interval(delay)
	for i in faces.size():
		var f: int = faces[i]
		tw.tween_callback(func() -> void:
			value = f
			queue_redraw())
		tw.tween_property(self, "_spin", (i + 1) * 0.9, duration / faces.size())
	tw.tween_callback(func() -> void:
		set_value(final)
		_spin = 0.0
		queue_redraw())
	tw.parallel().tween_property(self, "offset_transform_scale", Vector2(1.08, 1.08), 0.08)
	tw.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


func _draw() -> void:
	var s := minf(size.x, size.y)
	var r := Rect2((size - Vector2(s, s)) / 2, Vector2(s, s))
	if held:
		r.position.y -= 6
	var rad: int = look.get("radius", int(s * 0.2))
	var face: Color = look.get("face", Color("#FFFAF0"))
	var pip: Color = look.get("pip", Color("#1E2B26"))
	draw_set_transform(r.get_center(), sin(_spin) * 0.18, Vector2.ONE)
	var local := Rect2(-r.size / 2, r.size)
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.22 if held else 0.16)
	sh.set_corner_radius_all(rad)
	draw_style_box(sh, Rect2(local.position + Vector2(0, 4 if not held else 8), local.size))
	var sb := StyleBoxFlat.new()
	sb.bg_color = face
	if scoring and not held:
		sb.bg_color = face.lerp(look.get("scoring", Color("#F3D98B")), 0.45)
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = true
	sb.border_color = look.get("held_ring", Color("#C8962E")) if held else look.get("edge", Color(0, 0, 0, 0.25))
	sb.set_border_width_all(4 if held else 1)
	if has_focus():
		sb.border_color = pip
		sb.set_border_width_all(4)
	draw_style_box(sb, local)
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(1, 1, 1, 0.35)
	hi.set_corner_radius_all(rad)
	draw_style_box(hi, Rect2(local.position + Vector2(3, 3), Vector2(local.size.x - 6, local.size.y * 0.22)))
	for p in PIPS[value]:
		draw_circle(local.position + p * local.size, s * 0.085, pip, true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
		queue_redraw()
