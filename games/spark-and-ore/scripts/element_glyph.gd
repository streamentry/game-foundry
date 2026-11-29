extends Control
## One element's shape, drawn with _draw(). No font glyph is used, because the
## Godot fallback font lacks the usual geometric symbols (see test_glyphs.gd).

const Reactions=preload("res://scripts/reactions.gd")

var kind:String=""
var ink:Color=Color.WHITE


## Sets the shape for an element id, its ink colour and its size in canvas px.
func setup(id:String,color:Color,px:float)->void:
	kind=String(Reactions.SHAPE.get(id,""))
	ink=color
	custom_minimum_size=Vector2(px,px)
	queue_redraw()


func _draw()->void:
	if kind=="":
		return
	var c:Vector2=size*0.5
	var r:float=minf(size.x,size.y)*0.42
	match kind:
		"triangle_up":
			_poly(c,r,[Vector2(0,-1),Vector2(1,0.8),Vector2(-1,0.8)],true,1.0)
		"triangle_down":
			_poly(c,r,[Vector2(0,1),Vector2(1,-0.8),Vector2(-1,-0.8)],true,1.0)
		"triangle_left":
			_poly(c,r,[Vector2(-1,0),Vector2(0.8,-1),Vector2(0.8,1)],true,1.0)
		"triangle_right":
			_poly(c,r,[Vector2(1,0),Vector2(-0.8,-1),Vector2(-0.8,1)],true,1.0)
		"square":
			_poly(c,r,_square(),true,1.0)
		"small_square":
			_poly(c,r,_square(),true,0.5)
		"hollow_square":
			_poly(c,r,_square(),false,1.0)
		"diamond":
			_poly(c,r,_diamond(),true,1.0)
		"hollow_diamond":
			_poly(c,r,_diamond(),false,1.0)
		"circle":
			draw_circle(c,r,ink)
		"ring":
			draw_arc(c,r,0.0,TAU,40,ink,3.0,true)
		"star":
			_poly(c,r,[Vector2(0,-1),Vector2(0.22,-0.22),Vector2(1,0),Vector2(0.22,0.22),Vector2(0,1),Vector2(-0.22,0.22),Vector2(-1,0),Vector2(-0.22,-0.22)],true,1.0)
		"hexagon":
			var pts:Array=[]
			for k in range(6):
				var a:float=TAU*float(k)/6.0-PI/2.0
				pts.append(Vector2(cos(a),sin(a)))
			_poly(c,r,pts,true,1.0)
		"sun":
			draw_circle(c,r*0.5,ink)
			for k in range(8):
				var a2:float=TAU*float(k)/8.0
				var dir:Vector2=Vector2(cos(a2),sin(a2))
				draw_line(c+dir*r*0.7,c+dir*r,ink,3.0,true)
		"sprout":
			draw_line(c+Vector2(0,r*0.9),c+Vector2(0,-r*0.1),ink,3.0,true)
			draw_circle(c+Vector2(-r*0.45,-r*0.35),r*0.4,ink)
			draw_circle(c+Vector2(r*0.45,-r*0.45),r*0.4,ink)
		"magnet":
			draw_arc(c+Vector2(0,-r*0.1),r*0.7,0.0,PI,32,ink,r*0.45,true)
			draw_rect(Rect2(c+Vector2(-r*0.95,-r*0.1),Vector2(r*0.45,r*0.9)),ink)
			draw_rect(Rect2(c+Vector2(r*0.5,-r*0.1),Vector2(r*0.45,r*0.9)),ink)


func _square()->Array:
	return [Vector2(-0.8,-0.8),Vector2(0.8,-0.8),Vector2(0.8,0.8),Vector2(-0.8,0.8)]


func _diamond()->Array:
	return [Vector2(0,-1),Vector2(1,0),Vector2(0,1),Vector2(-1,0)]


## Filled polygon, or an outline of the same polygon when filled is false.
func _poly(c:Vector2,r:float,unit:Array,filled:bool,scale_factor:float)->void:
	var pts:PackedVector2Array=PackedVector2Array()
	for p in unit:
		pts.append(c+(p as Vector2)*r*scale_factor)
	if filled:
		draw_colored_polygon(pts,ink)
	else:
		var closed:PackedVector2Array=pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed,ink,3.0,true)
