extends RefCounted

var bank = 0
var target = 20
var fins = 2
var current = 0
var treasure = Vector2.ZERO
var bonus = false

func steer(x):
	if phase!="swim" or fins<=0 or result!="":
		return
	velocity.x = clampf((x-ball.x)*3.2,-210,210)
	fins -= 1

var haul = 0
var run = 1
var depth = 0
var aim = 0
var phase = "aim"
var result = ""
var ball = Vector2(0,140)
var velocity = Vector2.ZERO
var oysters = []
var drains = []
var trail = []
var level = 1
var hits = 0
var notice = ""
var rng = RandomNumberGenerator.new()

func _init(stage = 1):
	level = stage
	target = 20+2*(stage-1)
	rng.seed = stage*739
	setup()

func setup():
	phase = "aim"
	ball = Vector2(0,140)
	trail.clear()
	fins = 2
	current = (1 if (run+depth+level)%2 else -1) if level>=5 else 0
	oysters.clear()
	drains.clear()
	var slots = []
	for x in range(-3,4):
		for y in range(-3,3):
			slots.append(Vector2(x*42,y*39))
	for i in range(depth+1):
		drains.append(slots.pop_at(rng.randi_range(0,slots.size()-1)))
	for i in 24:
		oysters.append(slots.pop_at(rng.randi_range(0,slots.size()-1)))

	treasure = oysters[(level*3+depth*7+run)%oysters.size()]
	bonus = true

func dive():
	if result!="" or phase=="swim":
		return
	phase = "swim"
	notice = ""
	velocity = Vector2.UP.rotated(aim*0.16)*285

func cash(lost=false):
	if result!="" or (not lost and phase!="choice"):
		return
	if not lost:
		bank += haul
	notice = ("Lost %d" if lost else "Banked %d") % haul
	haul = 0
	depth = 0
	if bank>=target:
		result = "Treasure secured"
	elif run==3:
		result = "Tide went out"
	else:
		run += 1
		setup()

func tick(dt):
	if phase!="swim" or result!="":
		return
	velocity.x = clampf(velocity.x+current*dt*42,-240,240)
	ball += velocity*dt
	trail.append(ball)
	if trail.size()>18:
		trail.pop_front()
	if abs(ball.x)>148:
		velocity.x = -sign(ball.x)*abs(velocity.x)
	if ball.y < -148:
		velocity.y = abs(velocity.y)
	for p in drains:
		if ball.distance_to(p)<19:
			cash(true)
			return
	for p in oysters:
		if ball.distance_to(p)<18:
			oysters.erase(p)
			hits += 1
			haul += 1<<depth
			if p==treasure:
				haul += 2<<depth
				bonus = false
			velocity.x = clampf(velocity.x+sign(ball.x-p.x)*28,-240,240)
			break
	if ball.y>=141:
		depth += 1
		if depth<4:
			setup()
		phase = "choice"
		if depth==4:
			cash()
