extends Control
## Maple cribbage board drawn in _draw: four bands of holes, two tracks
## (cobalt = You, cranberry = Computer), serpentine path from start to 121.
## Visual only. Pegs glide and hop toward the goal the game reports; the
## game state (scores) is always the truth and never waits on this node.

const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const MAPLE := Color("#E5BE86")
const MAPLE_DEEP := Color("#B98B52")
const HOLE := Color("#7A5230")
const GOLD := Color("#E8B04A")
const INK := Color("#2A1E17")
const GOAL := 121
const HOLES_PER_BAND := 31
const BANDS := 4
const PAD_X := 18.0
const PAD_Y := 8.0
const ROW_H := 10.0
const BAND_GAP := 4.0
const PEG_R := 5.0
const MAX_MS := 1.0
const MS_PER_HOLE := 0.05

var shown: Array = [0.0, 0.0]
var goal: Array = [0, 0]
var moving: Array = [false, false]
var reduced := false
var owner_node: Node = null
var chip_text := ""
var chip_player := 0
var chip_alpha := 0.0
var _tweens: Array = [null, null]


func _ready() -> void:
	custom_minimum_size = Vector2(0, 110)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Moves player p's peg toward `target` holes. Instant with reduced motion.
func set_goal(p: int, target: int, instant: bool = false) -> void:
	target = clampi(target, 0, GOAL)
	if target == goal[p] and not moving[p]:
		return
	goal[p] = target
	var old: Variant = _tweens[p]
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if instant or reduced or not is_inside_tree():
		shown[p] = float(target)
		moving[p] = false
		queue_redraw()
		return
	var from: float = shown[p]
	var secs := clampf(absf(float(target) - from) * MS_PER_HOLE, 0.12, MAX_MS)
	var host: Node = owner_node if owner_node != null else self
	var tw := host.create_tween()
	_tweens[p] = tw
	moving[p] = true
	tw.tween_method(_set_shown.bind(p), from, float(target), secs)
	tw.tween_callback(_stop_moving.bind(p))


func _set_shown(v: float, p: int) -> void:
	shown[p] = v
	queue_redraw()


func _stop_moving(p: int) -> void:
	moving[p] = false
	shown[p] = float(goal[p])
	queue_redraw()


## Floating "+N" chip beside the peg that just scored; fades in about a second.
func flash_chip(p: int, text: String) -> void:
	chip_player = p
	chip_text = text
	chip_alpha = 1.0
	queue_redraw()
	if not reduced and is_inside_tree():
		var tw := (owner_node if owner_node != null else self).create_tween()
		tw.tween_property(self, "chip_alpha", 0.0, 1.1).set_delay(0.4)


func _pitch() -> float:
	return (size.x - PAD_X * 2.0) / float(HOLES_PER_BAND - 1)


func _band_top(band: int) -> float:
	return PAD_Y + band * (2.0 * ROW_H + BAND_GAP)


## Canvas point for a (fractional) position on track t. Position 0 is the start
## beside the board, 121 is home.
func peg_point(pos: float, t: int) -> Vector2:
	var q := pos - 1.0
	var band := clampi(floori(q / float(HOLES_PER_BAND)), 0, BANDS - 1)
	var idx := q - float(band * HOLES_PER_BAND)
	var ii := idx if band % 2 == 0 else float(HOLES_PER_BAND - 1) - idx
	var x := PAD_X + ii * _pitch()
	var y := _band_top(band) + t * ROW_H + ROW_H * 0.5
	return Vector2(x, y)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var rect := Rect2(Vector2.ZERO, Vector2(w, h))
	draw_rect(rect.grow(-1.0), MAPLE)
	draw_rect(Rect2(1, 1, w - 2, 3), Color(1, 1, 1, 0.22))
	# Faint grain lines give the strip a maple feel without any texture asset.
	for k in range(7):
		var gy := 5.0 + k * (h - 10.0) / 6.0
		draw_line(Vector2(4, gy), Vector2(w - 4, gy + 1.5), Color(MAPLE_DEEP, 0.18), 1.0)
	draw_rect(rect.grow(-1.0), MAPLE_DEEP, false, 2.0)
	# Holes.
	for band in range(BANDS):
		for t in range(2):
			for idx in range(HOLES_PER_BAND):
				var q := band * HOLES_PER_BAND + idx
				if q > GOAL - 1:
					continue
				var ii := idx if band % 2 == 0 else HOLES_PER_BAND - 1 - idx
				var c := Vector2(PAD_X + ii * _pitch(), _band_top(band) + t * ROW_H + ROW_H * 0.5)
				draw_circle(c, 2.4, HOLE)
				draw_circle(c + Vector2(0, -0.6), 1.2, Color(0, 0, 0, 0.25))
	# Home marks on both tracks.
	for t in range(2):
		var home := peg_point(float(GOAL), t)
		draw_arc(home, 5.0, 0.0, TAU, 20, GOLD, 2.0, true)
	# Pegs: cobalt = You (track 0), cranberry = Computer (track 1).
	for p in range(2):
		var pt := peg_point(float(shown[p]), p)
		if moving[p]:
			pt.y -= absf(sin(PI * fposmod(float(shown[p]), 1.0))) * 6.0
		draw_circle(pt + Vector2(1.0, 2.0), PEG_R, Color(0, 0, 0, 0.28))
		draw_circle(pt, PEG_R, COBALT if p == 0 else CRANBERRY)
		draw_arc(pt, PEG_R, 0.0, TAU, 20, Color.WHITE, 1.5, true)
	if chip_alpha > 0.01 and chip_text != "":
		var at := peg_point(float(shown[chip_player]), chip_player) + Vector2(10, -14)
		var font := get_theme_default_font()
		var fs := 18
		var tw := font.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pill := Rect2(at + Vector2(-4, -fs), Vector2(tw + 12, fs + 8))
		draw_rect(pill, Color(INK, chip_alpha * 0.92))
		draw_string(font, at + Vector2(2, 2), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MAPLE, chip_alpha))
