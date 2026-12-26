extends RefCounted

var lane = 1
var angle = 0.0
var gate = -1.6
var shots = 5
var marks = []
var slow = false
var ball = Vector2.ZERO
var velocity = Vector2.ZERO
var flight = 0.0
var level = 1
var result = ""
var blocks = []
var trail = []
var hits = 0

func _init(stage = 1):
	level = stage
	for i in 3:
		marks.append(Vector2.from_angle(-PI/2 + i*TAU/3 + (stage-1)*0.38)*57)
	for i in range(-6,7):
		for j in range(-6,7):
			var p = Vector2(i,j)*16
			if p.length() < 107 and marks.all(func(m):return m.distance_to(p)>19):
				blocks.append(p)

func switch_lane():
	if flight <= 0:
		lane = 1-lane

func tick(dt):
	if result != "":
		return
	var step = dt*(0.5 if slow else 1.0)
	gate -= step*(0.33+min(level,12)*0.04)
	if flight <= 0:
		angle += step*(1.65 if lane else 2.55)
		if abs(angle_difference(angle,gate)) < 0.18 and lane==0:
			shots -= 1
			flight = 3.4
			ball = Vector2.from_angle(angle)*113
			velocity = -ball.normalized().rotated(-0.35)*276
			trail.clear()
		return
	flight -= step
	ball += velocity*step
	trail.append(ball)
	if trail.size()>20:
		trail.pop_front()
	if ball.length() > 115 and velocity.dot(ball)>0:
		velocity = velocity.bounce(ball.normalized())
	for p in blocks:
		var d = ball-p
		if abs(d.x)<12 and abs(d.y)<12:
			blocks.erase(p)
			hits += 1
			if abs(d.x)>abs(d.y):
				velocity.x = -velocity.x
			else:
				velocity.y = -velocity.y
			break
	for m in marks:
		if ball.distance_to(m)<21:
			marks.erase(m)
			hits += 1
			if marks.is_empty():
				result = "All buoys lit"
			break
	if flight<=0:
		angle = gate+0.85
		if shots==0 and result=="":
			result = "Out of launches"
