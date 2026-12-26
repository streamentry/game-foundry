extends RefCounted

# Cardinal rays. A mirror flips x/y, with the sign selecting its slope.
var mirrors = []
var slopes = []
var lights = []
var chalk = []
var path = []
var lit = []
var level = 1
var tries = 0
var result = ""
var flying = false
var elapsed = 0.0
var hits = 0
var start = Vector2i(0,7)

# Route vertices, lamp cells and optional chalk, encoded as column * 10 + row.
# Each bend sets the solution slope. Players never need to guess a trajectory.
const BOARDS = [
	[[27,22,62],[25,23,52],[]],
	[[47,41,1],[37,44,11],[]],
	[[17,11,61,68],[14,31,65],[]],
	[[57,52,12,15,65],[55,32,45],[]],
	[[37,30,60,64,4],[35,50,14],[]],
	[[67,61,21,24,54,58],[64,41,34],[57]],
	[[17,12,42,46,66,60],[15,32,63],[13]],
	[[57,50,10,14,64,68],[54,30,66],[20]],
	[[27,21,61,65,5,0],[24,63,2],[41,25]],
	[[67,60,30,34,4,1,21],[65,32,11],[50]],
	[[17,10,60,63,33,36,56,58],[14,40,46],[62,35]],
	[[47,40,0,3,63,66,26,21],[44,1,24],[20,64]]
]

var history = []
var hint_index = -1
var solution = []

func point(v):
	return Vector2i(floori(v/10.0),v%10)

func _init(stage = 1):
	level = stage
	var board = BOARDS[level-1]
	var prev = start
	var route = board[0]
	for i in range(route.size()-1):
		var pivot = point(route[i])
		var next = point(route[i+1])
		var incoming = pivot-prev
		var outgoing = next-pivot
		var slope = signi((incoming.x+incoming.y)*(outgoing.x+outgoing.y))
		mirrors.append(pivot)
		solution.append(slope)
		slopes.append(slope if (level==1 and i==1) or (i>0 and (level+i)%3==0) else -slope)
		prev = pivot
	for v in board[1]:
		lights.append(point(v))
	for v in board[2]:
		chalk.append(point(v))

func hint():
	if flying or result!="":
		return
	hint_index = -1
	for i in mirrors.size():
		if slopes[i]!=solution[i]:
			hint_index = i
			return

func undo():
	if not history.is_empty() and not flying and result=="":
		slopes[history.pop_back()] *= -1
		hint_index = -1

func turn(i):
	if not flying and result=="" and i>=0 and i<mirrors.size() and not (level==1 and i==1):
		history.append(i)
		if history.size()>100:
			history.pop_front()
		hint_index = -1
		slopes[i] *= -1

func trace():
	var points = [start]
	var d = Vector2i.RIGHT
	var intact = chalk.duplicate()
	var pos = start
	for i in 180:
		pos += d
		if pos.x<0 or pos.x>6 or pos.y<0 or pos.y>8:
			break
		points.append(pos)
		var idx = mirrors.find(pos)
		if idx>=0:
			d = Vector2i(d.y,d.x)*int(slopes[idx])
		if intact.has(pos):
			intact.erase(pos)
			d = -d
		if pos==start and d==Vector2i.LEFT:
			if chalk.is_empty():
				break
			d = Vector2i.RIGHT
	return points

func fire():
	if flying or result!="":
		return
	hint_index = -1
	tries += 1
	path = trace()
	elapsed = 0.0
	lit.clear()
	flying = true

func tick(dt):
	if not flying:
		return
	elapsed += dt*(8 if path.size()<35 else 18)
	var index = mini(int(elapsed),path.size()-1)
	for i in range(index+1):
		var p = path[i]
		if lights.has(p) and not lit.has(p):
			lit.append(p)
			hits += 1
	if lit.size()==3:
		result = "Lanterns alight"
		flying = false
	elif index==path.size()-1:
		flying = false
