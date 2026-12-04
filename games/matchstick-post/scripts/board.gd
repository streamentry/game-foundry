extends Control

signal slot_tapped(slot: int)
const Rules = preload("res://scripts/rules.gd")
const SEGMENTS = [Vector4(0.15,0.05,0.85,0.05),Vector4(0.93,0.10,0.93,0.44),Vector4(0.93,0.56,0.93,0.90),Vector4(0.15,0.95,0.85,0.95),Vector4(0.07,0.56,0.07,0.90),Vector4(0.07,0.10,0.07,0.44),Vector4(0.15,0.50,0.85,0.50)]
var digits: Array = [0,0,0]
var op := "+"
var selected := -1
var source := -1
var success := false

func _ready() -> void:
	custom_minimum_size.y = 150
	resized.connect(queue_redraw)

func line_for(slot: int) -> PackedVector2Array:
	var width := minf(size.x-12.0,380.0)
	var w := width/5.0
	var h := w*1.58
	var origin := Vector2((size.x-width)/2.0,(size.y-h)/2.0)
	var p := origin+Vector2(float(Rules.digit_index(slot))*w*2.0,0)
	var s: Vector4 = SEGMENTS[slot%7]
	return PackedVector2Array([p+Vector2(s.x*w,s.y*h),p+Vector2(s.z*w,s.w*h)])

func _draw() -> void:
	var width := minf(size.x-12.0,380.0)
	var w := width/5.0
	var h := w*1.58
	var origin := Vector2((size.x-width)/2.0,(size.y-h)/2.0)
	if selected>=0 and not success:
		draw_rect(Rect2(origin+Vector2(selected*w*2.0-4,-5),Vector2(w+8,h+10)),Color("#a14f2b"),false,2)
	for slot in range(21):
		var line := line_for(slot)
		var on := Rules.occupied(digits,slot)
		var col := Color("#24644b") if on and success else (Color("#55352a") if on else Color("#ded0bc"))
		if slot==source:
			col = Color("#a14f2b")
		draw_line(line[0],line[1],col,9.0 if on else 3.0,true)
		if on:
			draw_circle(line[0],4.5,col)
	for i in range(2):
		draw_string(ThemeDB.fallback_font,origin+Vector2((i*2.0+1.30)*w,h*0.62),op if i==0 else "=",HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("#443529"))

func _gui_input(event: InputEvent) -> void:
	if success:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var best := -1
		var distance := 19.0
		for s in range(21):
			var line := line_for(s)
			var point := Geometry2D.get_closest_point_to_segment(event.position,line[0],line[1])
			var d: float = event.position.distance_to(point)
			if d<distance:
				distance=d
				best=s
		if best>=0:
			slot_tapped.emit(best)
			accept_event()
