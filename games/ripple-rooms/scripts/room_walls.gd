extends Control
## One square of the board. Draws the room walls on the sides where this square meets
## another room (5 px, ink), and the thin line between squares of the same room (1 px,
## soft ink). The outer edge of the board is drawn by the board card, so it is not drawn
## here. A selected square gets an inner frame, inset from its edges, so it never reads
## as a room wall. Lines are centred on the shared edge; both neighbours draw the same
## line, so the wall is whole whichever square is drawn last.

const WALL: float = 5.0
const THIN: float = 1.0
const FRAME: float = 3.0
const FRAME_INSET: float = 6.0

## Per side [left, top, right, bottom]: 0 on the board edge (the card draws it),
## 1 between squares of the same room, 2 between two rooms (a wall).
var sides: Array = [0, 0, 0, 0]
var selected: bool = false
var wall_color: Color = Color.BLACK
var thin_color: Color = Color.BLACK
var frame_color: Color = Color.BLACK
## A clash (two equal numbers breaking the rule) gets a 3 px inset frame in the error colour,
## like the clash mark on main. The "! " caption carries the same cue without colour.
var clashing: bool = false
var clash_color: Color = Color.BLACK

func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
    resized.connect(queue_redraw)

func show_walls(edges: Array, is_selected: bool, wall: Color, thin: Color, frame: Color, is_clash: bool = false, error: Color = Color.BLACK) -> void:
    sides = edges
    selected = is_selected
    wall_color = wall
    thin_color = thin
    frame_color = frame
    clashing = is_clash
    clash_color = error
    queue_redraw()

func _draw() -> void:
    var w: float = size.x
    var h: float = size.y
    for i in range(4):
        var kind: int = int(sides[i])
        if kind == 0:
            continue
        var width: float = WALL if kind == 2 else THIN
        var half: float = width * 0.5
        # Each end reaches past the corner only where the side across that corner is drawn;
        # at the board edge it stops, so the card's frame is never overdrawn.
        var rect: Rect2
        match i:
            0:
                var top_y: float = -half if int(sides[1]) != 0 else 0.0
                var bottom_y: float = h + half if int(sides[3]) != 0 else h
                rect = Rect2(-half, top_y, width, bottom_y - top_y)
            1:
                var left_x: float = -half if int(sides[0]) != 0 else 0.0
                var right_x: float = w + half if int(sides[2]) != 0 else w
                rect = Rect2(left_x, -half, right_x - left_x, width)
            2:
                var top_y2: float = -half if int(sides[1]) != 0 else 0.0
                var bottom_y2: float = h + half if int(sides[3]) != 0 else h
                rect = Rect2(w - half, top_y2, width, bottom_y2 - top_y2)
            _:
                var left_x2: float = -half if int(sides[0]) != 0 else 0.0
                var right_x2: float = w + half if int(sides[2]) != 0 else w
                rect = Rect2(left_x2, h - half, right_x2 - left_x2, width)
        draw_rect(rect, wall_color if kind == 2 else thin_color)
    # The selection frame wins over a clash frame, as on main (a selected square is not drawn as a clash).
    if selected:
        draw_rect(Rect2(FRAME_INSET, FRAME_INSET, w - 2.0 * FRAME_INSET, h - 2.0 * FRAME_INSET), frame_color, false, FRAME)
    elif clashing:
        draw_rect(Rect2(FRAME_INSET, FRAME_INSET, w - 2.0 * FRAME_INSET, h - 2.0 * FRAME_INSET), clash_color, false, FRAME)
