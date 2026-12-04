extends Control
## A ring of six leaves that opens out from a tile and fades. Decorative only: it never takes input.
const LEAVES: int = 6
const INK: Color = Color("#1D3A2F")
const LEAF_ALPHA: float = 0.85
const START_SCALE: float = 0.6
const END_SCALE: float = 1.25
const REACH: float = 0.36
const LEAF_POINTS: int = 12


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_recenter)
	_recenter()


## Starts the bloom: scale from 0.6 to 1.25 with a back ease while the alpha fades to zero, then frees itself.
func play(duration: float) -> void:
	_recenter()
	scale = Vector2(START_SCALE, START_SCALE)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(END_SCALE, END_SCALE), duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, duration)
	tween.finished.connect(queue_free)


func _recenter() -> void:
	pivot_offset = size * 0.5


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var reach: float = minf(size.x, size.y) * REACH
	var tint: Color = INK
	tint.a = LEAF_ALPHA
	for i in range(LEAVES):
		var angle: float = TAU * float(i) / float(LEAVES)
		draw_colored_polygon(_leaf(centre + Vector2.RIGHT.rotated(angle) * reach, angle, reach), tint)


## An ellipse standing radially out from the centre, `reach` px from the tile centre.
func _leaf(at: Vector2, angle: float, reach: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var half_length: float = reach * 0.42
	var half_width: float = reach * 0.22
	for k in range(LEAF_POINTS):
		var t: float = TAU * float(k) / float(LEAF_POINTS)
		points.append(at + Vector2(cos(t) * half_length, sin(t) * half_width).rotated(angle))
	return points
