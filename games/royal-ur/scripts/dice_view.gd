extends Control
## The four dice of the last throw, drawn as small four-cornered solids. A new throw tumbles
## them for a moment unless motion is reduced; the result is fixed before they start to move.

const Art = preload("res://scripts/art.gd")

const TUMBLE_S := 0.42

## Which of the four dice show a marked tip. Empty while no throw is on the table.
var faces: Array = []
## 1 when a tumble starts, 0 when it has settled.
var tumble := 0.0
var _spin := [0.7, -1.1, 1.4, -0.5]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func show_faces(next: Array, animate: bool) -> void:
	faces = next.duplicate()
	tumble = 1.0 if animate and not next.is_empty() else 0.0
	set_process(tumble > 0.0)
	queue_redraw()


func clear() -> void:
	show_faces([], false)


func _process(delta: float) -> void:
	tumble = maxf(0.0, tumble - delta / TUMBLE_S)
	if tumble <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var cell := minf(size.x / 4.0, size.y)
	var die := cell * 0.90
	var left := (size.x - cell * 4.0) / 2.0
	for i in 4:
		var c := Vector2(left + cell * (i + 0.5), size.y / 2.0)
		if faces.is_empty():
			Art.die_rest(self, c, die)
			continue
		var t := tumble
		var hop := Vector2(0, -sin(t * PI) * cell * 0.30 * (1.0 + 0.2 * i))
		var marked := bool(faces[i])
		if t > 0.25:
			marked = int(t * 14.0 + i) % 2 == 0
		Art.die(self, c + hop, die, marked, t * _spin[i] * 5.0)
