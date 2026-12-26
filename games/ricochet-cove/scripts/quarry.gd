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

func _init(stage = 1):
	level = stage
	var x = 1+(stage-1)%3
	var y = 1+int((stage-1)/3.0)%3
	var end = 6 if stage%2 or stage>=10 else 0
	mirrors = [Vector2i(x,7),Vector2i(x,y)]
	lights = [Vector2i(x,5),Vector2i(x,4),Vector2i(5 if end else 0,y)]
	slopes = [1, -1 if stage==1 or end==0 else 1]
	if stage>=4:
		mirrors.append(Vector2i(6 if end else 0,y))
		slopes.append(-1 if end else 1)
		lights[2] = Vector2i(6 if end else 0,6)
	if stage>=7:
		# The beam reverses once and retraces its path through the chalk.
		chalk = [Vector2i(x,6)]
	if stage>=10:
		mirrors.append(Vector2i(6 if end else 0,7))
		slopes.append(1 if end else -1)
		lights[2] = Vector2i(x+1,7)
	if stage>1 and stage%3==0:
		slopes[0] = -1

func turn(i):
	if not flying and result=="" and i>=0 and i<mirrors.size() and not (level==1 and i==1):
		slopes[i] *= -1

func trace():
	var points = [start]
	var d = Vector2i.RIGHT
	var intact = chalk.duplicate()
	var pos = start
	for i in 100:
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
	tries += 1
	path = trace()
	elapsed = 0
	lit.clear()
	flying = true

func tick(dt):
	if not flying:
		return
	elapsed += dt*8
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
