extends Control
## "Shore cleared" seal (idea 4): a sand-gold ring around a dark disc, a drawn wave and
## the words SHORE and CLEARED, laid over a solved board. Visual only: taps pass through
## to the letters beneath. It rests at -6 degrees. show_stamp(true) turns it in from -14
## degrees and shrinks it from 1.25 over SECONDS. With reduced motion it never animates.

const ACCENT := Color("#F2C97D")
const DISC := Color("#0F3F4C")
const WAVE := Color("#A6E3EC")
const DISC_ALPHA := 1.0
const REST_DEGREES := -6.0
const START_DEGREES := -14.0
const START_SCALE := 1.25
const SECONDS := 0.32
const RING := 3.0
const FONT_PX := 16
const WAVE_POINTS := 25

## When true the stamp never animates; show_stamp(true) still shows it at rest.
var reduced_motion := false
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = tr("Shore cleared")
	resized.connect(_centre)
	_centre()
	_rest()
	visible = false


## Shows the seal. With `animate` (and reduced motion off) it turns and shrinks in;
## otherwise it appears at rest at once.
func show_stamp(animate: bool) -> void:
	_kill()
	visible = true
	_centre()
	if animate and not reduced_motion and is_inside_tree():
		rotation_degrees = START_DEGREES
		scale = Vector2.ONE * START_SCALE
		modulate.a = 0.0
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(self, "rotation_degrees", REST_DEGREES, SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", Vector2.ONE, SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 1.0, SECONDS) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_rest()


## Hides the seal and puts its rest values back.
func hide_stamp() -> void:
	_kill()
	_rest()
	visible = false


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _rest() -> void:
	rotation_degrees = REST_DEGREES
	scale = Vector2.ONE
	modulate.a = 1.0


func _centre() -> void:
	pivot_offset = size / 2.0


func _draw() -> void:
	var centre := size / 2.0
	var radius := minf(size.x, size.y) / 2.0
	if radius <= RING:
		return
	draw_circle(centre, radius - RING, Color(DISC, DISC_ALPHA))
	draw_arc(centre, radius - RING / 2.0, 0.0, TAU, 72, ACCENT, RING, true)
	# The drawn wave: one smooth line across the middle of the disc.
	var half := radius * 0.5
	var points := PackedVector2Array()
	for i in range(WAVE_POINTS):
		var t := float(i) / float(WAVE_POINTS - 1)
		points.append(centre + Vector2(lerpf(-half, half, t), sin(t * TAU * 1.5) * radius * 0.07))
	draw_polyline(points, WAVE, 2.5, true)
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, centre.y - radius * 0.14), tr("SHORE"),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_PX, ACCENT)
	draw_string(font, Vector2(0, centre.y + radius * 0.14 + font.get_ascent(FONT_PX)), tr("CLEARED"),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_PX, ACCENT)
