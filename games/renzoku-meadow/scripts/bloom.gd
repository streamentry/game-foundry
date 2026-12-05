extends RefCounted
## The meadow bloom: one small five-petal flower drawn on each dotted edge of a solved board
## (see DESIGN.md section 6). Pure geometry only: no drawing and no timing here.
## Sized so that every flower stays inside the 12 px gap between two tiles (flower_rect never
## covers a digit tile); the tile size and gap are not changed for it.

const PETALS:int=5
const RADIUS:float=3.6
const PETAL_R:float=2.2
const HEART_R:float=1.8

## Petal centres at equal angles, the first one straight up (angle -PI/2). Deterministic.
static func petals(center:Vector2,radius:float=RADIUS)->Array:
    var out:Array=[]
    for k in range(PETALS):
        var angle:float=-PI*0.5+TAU*float(k)/float(PETALS)
        out.append(center+Vector2(cos(angle),sin(angle))*radius)
    return out

## Bounding box of every petal circle.
static func flower_rect(center:Vector2)->Rect2:
    var points:Array=petals(center)
    var lo:Vector2=points[0]
    var hi:Vector2=points[0]
    for p in points:
        lo=Vector2(minf(lo.x,p.x),minf(lo.y,p.y))
        hi=Vector2(maxf(hi.x,p.x),maxf(hi.y,p.y))
    var pad:Vector2=Vector2(PETAL_R,PETAL_R)
    return Rect2(lo-pad,hi-lo+pad*2.0)

## True when the flower never intersects either digit tile (touching is allowed).
static func fits_gap(center:Vector2,tile_a:Rect2,tile_b:Rect2)->bool:
    var box:Rect2=flower_rect(center)
    return not box.intersects(tile_a) and not box.intersects(tile_b)
