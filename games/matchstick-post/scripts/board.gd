extends Control

signal slot_tapped(slot: int)
const Rules = preload("res://scripts/rules.gd")
const SEGMENTS = [Vector4(0.15,0.05,0.85,0.05),Vector4(0.93,0.10,0.93,0.44),Vector4(0.93,0.56,0.93,0.90),Vector4(0.15,0.95,0.85,0.95),Vector4(0.07,0.56,0.07,0.90),Vector4(0.07,0.10,0.07,0.44),Vector4(0.15,0.50,0.85,0.50)]
const PAPER := Color("#f8f0e1")
const INK := Color("#443529")
const LIFT_OFFSET := Vector2(-6,-6)
var digits: Array = [0,0,0]
var op := "+"
var selected := -1
var source := -1
var success := false
var slide_from := -1
var slide_to := -1
var slide := 1.0
var stamp := 1.0
var stamp_label := ""
var motion_tween: Tween
const SLIDE_SECONDS := 0.28
const STAMP_SECONDS := 0.18
const POSTMARK := Color("#a14f2b")

func _ready() -> void:
	custom_minimum_size.y = 180
	resized.connect(queue_redraw)

static func slot_style(on: bool, lifted: bool, solved: bool) -> Dictionary:
	if lifted:
		return {"shape": "lifted", "color": Color("#a14f2b"), "width": 9.0}
	if on and solved:
		return {"shape": "solved", "color": Color("#24644b"), "width": 9.0}
	if on:
		return {"shape": "solid", "color": Color("#55352a"), "width": 9.0}
	return {"shape": "dashed", "color": Color("#8a7660"), "width": 3.0}

static func _linear(c: float) -> float:
	return c/12.92 if c <= 0.03928 else pow((c+0.055)/1.055,2.4)

static func _luminance(c: Color) -> float:
	return 0.2126*_linear(c.r)+0.7152*_linear(c.g)+0.0722*_linear(c.b)

static func contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la,lb)+0.05)/(minf(la,lb)+0.05)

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
		var line := _line_at(slot)
		var on := Rules.occupied(digits,slot)
		var lifted := slot==source
		var style := slot_style(on,lifted,success)
		var col: Color = style["color"]
		var shape: String = style["shape"]
		var offset := LIFT_OFFSET if lifted else Vector2.ZERO
		var a := line[0]+offset
		var b := line[1]+offset
		if shape=="dashed":
			draw_dashed_line(a,b,col,float(style["width"]),7.0)
		else:
			draw_line(a,b,col,float(style["width"]),true)
		if on:
			draw_circle(a,4.5,col)
		if lifted:
			draw_arc(a,7.0,0.0,TAU,32,Color("#a14f2b"),2.5,true)
	for i in range(2):
		draw_string(ThemeDB.fallback_font,origin+Vector2((i*2.0+1.30)*w,h*0.62),op if i==0 else "=",HORIZONTAL_ALIGNMENT_LEFT,-1,28,INK)
	if success:
		_draw_solved_badge(origin,h,width)
	if success and stamp>0.0:
		_draw_postmark()

func _line_at(slot: int) -> PackedVector2Array:
	var line := line_for(slot)
	if success and slide<1.0 and slide_from>=0 and slide_to>=0 and slot==slide_to:
		var start := line_for(slide_from)
		var e := 1.0-(1.0-slide)*(1.0-slide)
		return PackedVector2Array([start[0].lerp(line[0],e),start[1].lerp(line[1],e)])
	return line

func _draw_postmark() -> void:
	var font := ThemeDB.fallback_font
	var text := stamp_label if not stamp_label.is_empty() else "POSTED"
	var text_width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	# Inner ring always clears the word, whatever the font metrics.
	var inner := maxf(30.0,text_width/2.0+12.0)
	var centre := Vector2(size.x-inner-10.0,inner+10.0)
	draw_arc(centre,(inner+6.0)*stamp,0.0,TAU,64,POSTMARK,3.0,true)
	draw_arc(centre,inner*stamp,0.0,TAU,56,POSTMARK,1.5,true)
	if stamp<0.5:
		return
	draw_set_transform(centre,deg_to_rad(-8.0),Vector2(stamp,stamp))
	draw_string(font,Vector2(-text_width/2.0,5.0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,POSTMARK)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func play_solve(from_slot: int, to_slot: int, reduce_motion: bool) -> void:
	_kill_motion()
	slide_from=from_slot
	slide_to=to_slot
	if reduce_motion:
		_settle()
		return
	slide=0.0
	stamp=0.0
	motion_tween=create_tween()
	motion_tween.tween_method(_set_slide,0.0,1.0,SLIDE_SECONDS)
	motion_tween.tween_method(_set_stamp,0.0,1.0,STAMP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion_tween.tween_callback(_settle)
	queue_redraw()

func finish_motion() -> void:
	_kill_motion()
	_settle()

func is_animating() -> bool:
	return motion_tween != null and motion_tween.is_running()

func _set_slide(value: float) -> void:
	slide=value
	queue_redraw()

func _set_stamp(value: float) -> void:
	stamp=value
	queue_redraw()

func _settle() -> void:
	slide=1.0
	stamp=1.0
	queue_redraw()

func _kill_motion() -> void:
	if motion_tween != null:
		motion_tween.kill()
		motion_tween=null

func _draw_solved_badge(origin: Vector2, h: float, width: float) -> void:
	var font := ThemeDB.fallback_font
	var text := "SOLVED"
	var font_size := 20
	var mark := 22.0
	var text_width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+mark
	var baseline := origin.y+h+22.0
	var pos := Vector2((size.x-text_width)/2.0,baseline)
	if baseline+6.0 > size.y:
		pos = Vector2(origin.x+width-text_width,origin.y+font_size)
	var green := Color("#24644b")
	# Drawn check mark: the fallback font may lack U+2713.
	draw_polyline(PackedVector2Array([pos+Vector2(1,-8),pos+Vector2(6,-3),pos+Vector2(15,-15)]),green,3.0,true)
	draw_string(font,pos+Vector2(mark,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,green)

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
