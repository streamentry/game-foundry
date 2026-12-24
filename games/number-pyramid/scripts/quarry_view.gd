extends Control
## The painted quarry behind the pyramid. The picture is anchored at its foot, so the stone ledge
## stays under the pyramid at every size; only sky is cut away on wide screens.

const VALLEY=preload("res://assets/art/valley.png")


func _ready()->void:
    resized.connect(queue_redraw)


func _draw()->void:
    var picture:Vector2=VALLEY.get_size()
    var zoom:float=maxf(size.x/picture.x,size.y/picture.y)
    var shown:Vector2=size/zoom
    draw_texture_rect_region(VALLEY,Rect2(Vector2.ZERO,size),Rect2(Vector2((picture.x-shown.x)*0.5,picture.y-shown.y),shown))
