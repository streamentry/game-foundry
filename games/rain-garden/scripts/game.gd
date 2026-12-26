extends "board.gd"

const WATER = Color("167883")
const LEAF = Color("366d50")
const PETAL = Color("de5641")
const SUN = Color("f7bd58")
var paths = []
var rocks = []
var gates = []
var goals = []
var plans = []
var active = 0
var work = 0


func style():
	title = "Rain Garden"
	base = Color("faf2d9")
	front = Color("183e38")
	secondary = Color("d9e7cd")
	accent = Color("146257")
	primary = PAPER
	curve = 23
	end_word = "In full bloom"
	guide = ["Start at the glowing spring.","Drag or tap one row downhill.","Step straight or diagonally.","Pass the gold dew rings in order.","A stone blocks the flow.","Finish at the flower bud.","Streams cannot share a pool.","Tap an earlier pool to trim a route.","Hint takes one step or backs up."]

func setup():
	var rng = RandomNumberGenerator.new()
	rng.seed = level*1799
	paths = []
	goals = []
	gates = []
	rocks = []
	plans = []
	active = 0
	work = 0
	var count = 1 if level<=4 else (2 if level<=16 else 3)
	for i in count:
		var x = rng.randi_range(0,5) if count==1 else i*(6/count)+rng.randi_range(0,6/count-1)
		plans.append([x])
	for y in range(1,7):
		for i in count:
			var low = 0 if i==0 else plans[i-1][y]+1
			var high = 5 if i==count-1 else plans[i+1][y-1]-1
			var last = plans[i][-1]
			plans[i].append(rng.randi_range(maxi(last-1,low),mini(last+1,high)))
		if y<6:
			var free = []
			for x in 6:
				if plans.all(func(r):return r[y]!=x):
					free.append(x)
			for k in mini(free.size(),1+int(level>=10)+int(level>=21)):
				rocks.append(Vector2i(free.pop_at(rng.randi_range(0,free.size()-1)),y))
	for route in plans:
		paths.append([route[0]])
		var gate = {3:route[3]} if level<8 else {2:route[2],4:route[4]}
		gates.append(gate)
		goals.append(route[6])

func valid(i,y,x):
	if x<0 or x>5 or y>6 or abs(paths[i][-1]-x)>1 or Vector2i(x,y) in rocks:
		return false
	if gates[i].get(y,x)!=x or (y==6 and x!=goals[i]):
		return false
	for j in paths.size():
		if j==i: continue
		if paths[j].size()>y and paths[j][y]==x: return false
		if gates[j].get(y,-1)==x: return false
		if j<i and paths[j][y]>=x: return false
		if x>5-(paths.size()-i-1): return false
	return true

func apply_move(a):
	if active>=paths.size(): return false
	var r = paths[active]
	if a<0:
		if -a>=r.size(): return false
		r.resize(-a)
	elif valid(active,r.size(),a):
		r.append(a)
		if r.size()==7:
			active+=1
	else:
		say("Follow open pools downhill")
		return false
	work+=1
	return true

func solved():
	return active==paths.size()

# Extend the player's actual route. A hint may not strand a later stream.
func continuations(row,idx,prev,current,dead) -> Variant:
	if row==7: return []
	if idx==paths.size():
		var key = str(row,current)
		if dead.has(key): return null
		var rest = continuations(row+1,0,current,[],dead)
		if rest!=null: return [current]+rest
		dead[key]=true
		return null
	var low = maxi(0,prev[idx]-1)
	if idx>0: low=maxi(low,current.back()+1)
	for x in range(low,mini(5,prev[idx]+1)+1):
		if paths[idx].size()>row and paths[idx][row]!=x: continue
		if row==6 and goals[idx]!=x: continue
		if gates[idx].get(row,x)!=x or Vector2i(x,row) in rocks: continue
		var result = continuations(row,idx+1,prev,current+[x],dead)
		if result!=null: return result
	return null

func suggestion():
	if solved(): return null
	var route: Variant = continuations(1,0,paths.map(func(r):return r[0]),[],{})
	if route==null: return "back"
	return route[paths[active].size()-1][active]

func spot(x,y):
	return mid+Vector2((x-2.5)*55,(y-3)*53-3)

func touch(p,motion):
	if solved(): return
	var r = paths[active]
	var y = roundi((p.y-mid.y+3)/53.0+3)
	var x = roundi((p.x-mid.x)/55.0+2.5)
	if p.distance_to(spot(x,y))>29 or y<0 or y>6: return
	if motion and y>r.size() and abs(x-r[-1])<=y-r.size()+1:
		var from_x = r[-1]
		var from_y = r.size()-1
		for j in range(from_y+1,y):
			var step = roundi(lerpf(from_x,x,float(j-from_y)/(y-from_y)))
			if not valid(active,j,step): return
			play(step)
	if y<r.size()-1 and r[y]==x:
		play(-(y+1))
	elif y==r.size():
		play(x)
	elif not motion and y!=r.size()-1:
		say("Start at the rippling pool")

func flower(p,open_bud,i):
	var c = [PETAL,Color("9b5b94"),Color("d68124")][i]
	line(p,p+Vector2(0,27),LEAF,4)
	for side in [-1,1]:
		var stem = p+Vector2(0,23)
		shape([stem,stem+Vector2(7*side,-11),stem+Vector2(19*side,-13),stem+Vector2(12*side,-3)],LEAF)
	if open_bud:
		for k in 7:
			dot(p+Vector2.from_angle(k*TAU/7+t*0.24)*12,9,c)
		dot(p,8,SUN)
	else:
		dot(p,12,c)
		dot(p+Vector2(-3,-4),4,PAPER)

func board():
	txt(195,91,"GARDEN  %02d     /     %d of %d in bloom"%[level,active,paths.size()],17)
	var u = mid.y-216
	dot(Vector2(306,u+38),34,SUN)
	for i in 3:
		var cx = 84+i*86+sin(t*0.22+i)*9
		for j in 4:
			dot(Vector2(cx+18*j-27,u+22-8*sin(j)),13+3*sin(j),Color("a6cfca"))
		for j in 6:
			var p = Vector2(cx+j*9-24,u+38+fmod(t*26+j*11,26))
			line(p,p+Vector2(-2,5),WATER,1.5)
	for y in 7:
		var py = spot(0,y).y
		var rect = Rect2(19,py-22,352,50)
		box(rect,Color("8db077"),22)
		box(Rect2(19,py-24,352,46),Color("d0dfa5") if y%2 else Color("bcd699"),21)
		for side in [-1,1]:
			var stem = Vector2(195+side*171,py+19)
			for k in 3:
				var a = stem-Vector2(side*3*k,7*k)
				var b = a+Vector2(side*(8 if k%2 else -9),-13)
				shape([a,b+Vector2(-4,6),b,b+Vector2(4,7)],LEAF if k%2 else Color("559062"))
			if (y+side)%3==0:
				dot(stem-Vector2(0,24),6,PAPER)
				dot(stem-Vector2(0,24),3,SUN)
		for j in 12:
			var p = Vector2(33+j*29,py+9*sin(j*73+y))
			line(p,p+Vector2(-3,-4),Color("98ba77"),2)
		for x in 6:
			var p = spot(x,y)
			if Vector2i(x,y) in rocks:
				dot(p,17,Color("637761"))
				dot(p+Vector2(-3,-4),13,Color("8b9982"))
				line(p+Vector2(-9,-7),p+Vector2(-4,-10),Color("d5d7b4"),3)
			else:
				dot(p,9,Color("83ae83"))
				dot(p,6,Color("f3efce"))
				if not solved() and y==paths[active].size() and valid(active,y,x):
					ring(p,17,WATER,2)
	for i in paths.size():
		var r = paths[i]
		for y in range(1,r.size()):
			var a = spot(r[y-1],y-1)
			var b = spot(r[y],y)
			line(a,b,WATER,14)
			line(a,b,Color("67c9c7"),9)
			dot(b,6,WATER)
			for j in 5:
				var f = fmod(t*0.94+j/5.0,1.0)
				dot(a.lerp(b,f)+Vector2(2.4*sin(t*6+j),0),1.2+0.25*j,PAPER)
		for y in gates[i]:
			var p = spot(gates[i][y],y)
			ring(p,14,Color("885220"),5)
			ring(p,14,SUN,3)
			if i==active: ring(p,19+sin(3*t),Color("925220"),1.7)
		flower(spot(goals[i],6),i<active,i)
		var source = spot(r[0],0)
		dot(source,16,WATER)
		dot(source+Vector2(-3,-3),7,Color("92ede1"))
		if i==active:
			var p = spot(r[-1],r.size()-1)
			ring(p,20+sin(t*4)*2,WATER,3)
			dot(p,12,WATER)
			dot(p,6,PAPER)
	txt(195,h-99,"Draw downhill through the gold rings" if not solved() else "Your garden is flowering",17)
