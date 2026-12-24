extends Control
## The printed hillside behind the title and the ladder: by day while a ladder is open, and at
## golden evening, with the cottage lit, once the goal is reached. It starts under the
## title; the cottage looks out above the ladder on phones and stands behind it on tablets. The foot
## fades into the page.

const DAY=preload("res://assets/art/lane.png")
const EVENING=preload("res://assets/art/lane-gold.png")
const PAGE:=Color("#173526")

var evening:bool=false
## The text above the hill. The picture starts its tree and cottage below it, at any text size.
var above:Control=null
## Share of the picture that is plain sky before the tree begins.
const PLAIN_SKY:=0.10


func _ready()->void:
    resized.connect(queue_redraw)
    if above!=null:above.item_rect_changed.connect(queue_redraw)


func show_evening(on:bool)->void:
    if evening==on:return
    evening=on
    queue_redraw()


## Where the tree and the hill may begin: right under the title.
func hill_top()->float:
    return 0.0 if above==null else above.get_global_rect().end.y-get_global_rect().position.y


func _draw()->void:
    var picture:Texture2D=EVENING if evening else DAY
    var full:Vector2=picture.get_size()
    var head:float=hill_top()
    var zoom:float=maxf(size.x/full.x,maxf(size.y-head,1.0)/(full.y*(1.0-PLAIN_SKY)))
    var side:float=(full.x-size.x/zoom)*0.5
    # Plain sky is stretched to the end of the text; the hill keeps its proportions below it.
    draw_texture_rect_region(picture,Rect2(0,0,size.x,head+1.0),Rect2(side,0,size.x/zoom,full.y*PLAIN_SKY))
    draw_texture_rect_region(picture,Rect2(0,head,size.x,size.y-head),
        Rect2(side,full.y*PLAIN_SKY,size.x/zoom,(size.y-head)/zoom))
    var fade:float=28.0
    var top:float=size.y-fade
    draw_polygon(PackedVector2Array([Vector2(0,top),Vector2(size.x,top),size,Vector2(0,size.y)]),
        PackedColorArray([Color(PAGE,0.0),Color(PAGE,0.0),PAGE,PAGE]))
