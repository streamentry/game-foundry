extends SceneTree
const Q = preload("../scripts/quarry.gd")
const T = preload("../scripts/tidewheel.gd")
const D = preload("../scripts/diver.gd")
var failures = 0
func check(ok, label):
	if not ok:
		print("FAIL ",label)
		failures+=1

func _init():
	for n in range(1,13):
		var guided = Q.new(n)
		for i in guided.mirrors.size():
			guided.hint()
			if guided.hint_index<0:
				break
			guided.turn(guided.hint_index)
		var route = guided.trace()
		check(guided.lights.all(func(lamp): return route.has(lamp)),["guided",n])
		var solved = false
		for mask in (1<<Q.new(n).mirrors.size()):
			var q = Q.new(n)
			for i in q.mirrors.size():
				if mask & (1<<i):
					q.turn(i)
			q.fire()
			for j in 1750:
				q.tick(1.0/120)
				if not q.flying:
					break
			if q.result!="":
				solved = true
				break
		check(solved,["quarry",n])
		var wins = 0
		for mask in 32:
			var t = T.new(n)
			for i in 4200:
				if t.flight<=0:
					t.lane = int(i%180 < (mask+1)*5)
				t.tick(1.0/120)
				if t.result!="":
					break
			if t.marks.is_empty():
				wins+=1
		print(n," tide wins ",wins)
		check(wins>0,["tide",n])
		var d = D.new(n)
		for i in 20:
			if d.result!="":
				break
			if d.phase=="choice" and d.haul+d.bank>=d.target:
				d.cash()
				break
			for a in range(-4,5):
				d.aim = a
				var sim = D.new(n)
				sim.oysters = d.oysters.duplicate()
				sim.drains = d.drains.duplicate()
				sim.aim = a
				sim.current = d.current
				sim.treasure = d.treasure
				sim.dive()
				for j in 600:
					sim.tick(1.0/120)
				if sim.haul>=3:
					break
			d.dive()
			for j in 600:
				d.tick(1.0/120)
		check(d.bank>=d.target,["dive",n,d.bank])
	var t = T.new()
	t.switch_lane()
	for i in 300:
		t.tick(1.0/120)
		if t.pulse:
			break
	t.boost(Vector2(0,-60))
	var redirected = t.velocity
	t.boost(Vector2(0,60))
	check(not t.pulse and redirected==t.velocity,"one boost per launch")
	var d = D.new()
	d.dive()
	d.steer(40)
	d.steer(-40)
	d.steer(70)
	check(d.fins==0 and d.velocity.x<0,"steering cap")
	d = D.new()
	d.oysters = [Vector2(0,100)]
	d.treasure = d.oysters[0]
	d.drains = []
	d.dive()
	for i in 400:
		d.tick(1.0/120)
	check(d.haul==3 and d.phase=="choice","gold shell")
	d = D.new()
	d.depth = 3
	d.haul = 15
	d.drains = []
	d.oysters = []
	d.dive()
	for i in 400:
		d.tick(1.0/120)
	check(d.bank==15 and d.run==2,"automatic bank")
	d = D.new()
	d.bank = 9
	d.haul = 15
	d.drains = [Vector2(0,100)]
	d.dive()
	for i in 50:
		d.tick(1.0/120)
	check(d.bank==9 and d.haul==0 and d.run==2,"bank")
	print("Failures ",failures)
	quit(int(failures>0))
