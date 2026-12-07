extends Control
## Decorative ember frame that fades out over one board cell after a first forge or a
## high-tier merge. It ignores the mouse, never blocks a move, and frees itself
## when its tween ends. main.gd never adds one when Reduce motion is on.

const Reactions=preload("res://scripts/reactions.gd")
const SECONDS:float=0.45
const FROM_SCALE:float=1.0
const TO_SCALE:float=1.12
const WIDTH:float=4.0

var ring_color:Color=Color.WHITE


func _notification(what:int)->void:
	if what==NOTIFICATION_RESIZED:
		pivot_offset=size*0.5
		queue_redraw()


## A rounded frame that traces the tile edge, so it never covers the tile's name or tier.
func _draw()->void:
	var frame:=StyleBoxFlat.new()
	frame.draw_center=false
	frame.border_color=ring_color
	frame.set_border_width_all(int(WIDTH))
	frame.set_corner_radius_all(12)
	draw_style_box(frame,Rect2(Vector2.ZERO,size))


## Board indices that get a ring after a changing move: a cell whose id changed to
## a tier of RING_VALUE or more, or an element forged for the first time. Base
## elements never get a ring. before and cells are the board arrays.
static func ring_indices(before:Array,cells:Array,fresh:Array,ring_value:int)->Array:
	var out:Array=[]
	for i in range(cells.size()):
		var cell:Dictionary=cells[i]
		if cell.is_empty() or Reactions.BASE.has(cell["id"]):
			continue
		var id:String=cell["id"]
		var prev:Dictionary=before[i]
		var changed:bool=String(prev.get("id",""))!=id
		if (changed and Reactions.value_of(id)>=ring_value) or fresh.has(id):
			out.append(i)
	return out


## Covers the cell panel with this ring and fades it out in SECONDS.
func play_on(cell:Control,color:Color)->void:
	ring_color=color
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cell.add_child(self)
	modulate.a=1.0
	scale=Vector2(FROM_SCALE,FROM_SCALE)
	var tw:Tween=create_tween().set_parallel(true)
	tw.tween_property(self,"modulate:a",0.0,SECONDS).from(1.0)
	tw.tween_property(self,"scale",Vector2(TO_SCALE,TO_SCALE),SECONDS).from(Vector2(FROM_SCALE,FROM_SCALE))
	tw.finished.connect(queue_free)


## The small pop every changed tile gets: 90% to 100% scale, ease-out with a slight overshoot.
static func pop(panel:Control,seconds:float)->void:
	panel.pivot_offset=panel.custom_minimum_size/2.0
	panel.scale=Vector2(0.9,0.9)
	var tween:=panel.create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(panel,"scale",Vector2.ONE,seconds)
