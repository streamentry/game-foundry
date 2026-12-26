extends "board.gd"

# A state is the north-west footprint corner, orientation (0, X, Z) and bridge latch.
const DIR = [Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT]

const BRASS = Color("ffc365")
const JADE = Color("5bd4bd")
var terrain = {}
var target = Vector2i.ZERO
var start = Vector4i(0,3,0,0)
var pose = start
var par = 0
var prev = start
var turn = -1
var stamp = 0.0
var cached_level = -1

func style():
	title = "Stone Passage"
	base = Color("101d2a")
	front = Color("fcf0d5")
	accent = BRASS
	secondary = Color("273c50")
	curve = 4
	end_word = "Passage opened"
	guide = ["Stand upright on the gold shrine.","Swipe along a tile edge or tap","a direction below the ruin.","Cracked tiles only hold flat stone.","Cross a jade plate to open the bridge.","You can reuse an open bridge.","Hint rolls one step on a short path.","Undo recovers any stranded stone."]

func tiles(s):
	var p = Vector2i(s.x,s.y)
	if s.z==0: return [p]
	return [p,p+(Vector2i.RIGHT if s.z==1 else Vector2i.DOWN)]

func roll(s,k):
	var d = DIR[k]
	var axis = 1 if d.x!=0 else 2
	var b = s
	var dist = 1
	if s.z==0:
		b.z = axis
		if d.x+d.y<0: dist = 2
	elif s.z==axis:
		b.z = 0
		if d.x+d.y>0: dist = 2
	b.x+=d.x*dist
	b.y+=d.y*dist
	for p in tiles(b):
		var kind = terrain.get(p,"hole")
		if kind=="hole" or (kind=="crack" and b.z==0) or (kind=="bridge" and s.w==0):
			return s
		if kind=="plate": b.w=1
	return b

func search(origin,goal=Vector2i(-1,-1)):
	var paths = {origin:[]}
	var queue = [origin]
	var index = 0
	while index<queue.size():
		var a = queue[index]
		index+=1
		if a.x==goal.x and a.y==goal.y and a.z==0: return paths[a]
		for k in 4:
			var b = roll(a,k)
			if not paths.has(b):
				paths[b] = paths[a]+[k]
				queue.append(b)
	return paths if goal.x<0 else []

func setup():
	pose = start
	turn = -1
	if cached_level==level: return
	cached_level = level
	var rng = RandomNumberGenerator.new()
	rng.seed = 941*level
	var locked = level>=9
	for attempt in 120:
		terrain.clear()
		for x in 7:
			for y in 7:
				var p = Vector2i(x,y)
				if locked and x==3:
					if abs(y-3)<=1: terrain[p]="bridge"
				elif rng.randf()>0.06+0.006*level:
					terrain[p] = "crack" if level>=5 and rng.randf()<0.11 else "rock"
		terrain[Vector2i(0,3)]="rock"
		if locked: terrain[Vector2i(2,rng.randi_range(0,6))]="plate"
		var routes = search(start)
		par = 0
		for state in routes:
			if state.z==0 and state.x>=4 and routes[state].size()>par:
				target = Vector2i(state.x,state.y)
				par = routes[state].size()
		if par>=mini(5+level/3,11): return
	push_error("Unable to build route")

func apply_move(k):
	var next = roll(pose,k)
	if next==pose:
		say("No support for that roll")
		return false
	prev = pose
	pose = next
	turn = k
	stamp = t
	return true

func cleared():
	turn = -1

func solved():
	return pose.z==0 and Vector2i(pose.x,pose.y)==target

func suggestion():
	var path = search(pose,target)
	return path[0] if path.size() else "back"

func key(k):
	var i = [KEY_LEFT,KEY_UP,KEY_DOWN,KEY_RIGHT].find(k)
	if i>=0: play(i)

func gesture(v):
	play((1 if v.x>0 else 0)+(2 if v.y>=0 else 0))

func project(v):
	return mid+Vector2((v.x-v.z)*26,(v.x+v.z-7)*15-v.y*34-14)

func tile(p,z=0.0):
	return project(Vector3(p.x+0.5,z,p.y+0.5))

func diamond(p,c,size):
	shape([p+Vector2(0,-15)*size,p+Vector2(26,0)*size,p+Vector2(0,15)*size,p-Vector2(26,0)*size],c)

func slab(p,kind):
	var a = tile(p)
	var depth = 17 if kind!="bridge" else 7
	var color = Color("698499") if (p.x+p.y)%2 else Color("7793a5")
	if kind=="bridge" and pose.w==0:
		diamond(a,Color("25525a"),0.86)
		diamond(a,base,0.72)
		return
	if kind=="plate" or kind=="bridge": color = JADE
	if p==target: color = BRASS
	var b = a+Vector2(0,depth)
	shape([a+Vector2(-25,0),a+Vector2(0,15),b+Vector2(0,15),b+Vector2(-25,0)],color.darkened(0.56))
	shape([a+Vector2(25,0),a+Vector2(0,15),b+Vector2(0,15),b+Vector2(25,0)],color.darkened(0.33))
	diamond(a,color,0.97)
	if p==target:
		diamond(a,INK,0.69)
		diamond(a,BRASS,0.33+0.06*sin(t*4))
	elif kind=="plate":
		ring(a,8,INK,3)
	elif kind=="crack":
		var q = a-Vector2(11,8)
		for v in [Vector2(14,6),Vector2(-8,4),Vector2(13,7)]:
			line(q,q+v,INK,2)
			q+=v

func prism():
	var u = clampf((t-stamp)/0.21,0,1)
	var moving = turn>=0 and u<1 and not calm
	var a = prev if moving else pose
	var size = Vector3(2 if a.z==1 else 1,2 if a.z==0 else 1,2 if a.z==2 else 1)
	var origin = Vector3(a.x,0,a.y)
	var center = origin+size/2
	var points = []
	var rot = Basis.IDENTITY
	var pivot = center
	if moving:
		var d = Vector3(DIR[turn].x,0,DIR[turn].y)
		pivot = center+size*d*0.5
		pivot.y=0
		rot=Basis(Vector3.UP.cross(d),sin(u*PI*0.5)*PI*0.5)
	for i in 8:
		var vertex = Vector3(i&1,(i>>1)&1,(i>>2)&1)
		var v = center+(vertex-Vector3.ONE*0.5)*(size-Vector3.ONE*0.07)
		points.append(project(pivot+rot*(v-pivot)))
	var faces = [[2,3,7,6],[4,5,7,6],[1,5,7,3],[0,1,5,4],[0,1,3,2],[0,4,6,2]]
	var normals = [Vector3.UP,Vector3.BACK,Vector3.RIGHT,Vector3.DOWN,Vector3.FORWARD,Vector3.LEFT]
	for i in 6:
		var n = rot*normals[i]
		if n.dot(Vector3(1,0.88,1))<0.001: continue
		var poly = []
		for k in faces[i]: poly.append(points[k])
		var c = Color("fff1cc").darkened(clampf(0.22-n.y*0.22+n.z*0.19,0,0.56))
		shape(poly,c)
		for j in 4: line(poly[j],poly[(j+1)%4],Color("533e30"),1.4)
		if n.y>0.98:
			var m = (poly[0]+poly[2])*0.5
			diamond(m,Color("b3753d"),0.42)
			diamond(m,c,0.23)

func board():
	txt(195,91,"RUIN %02d    /    %d ROLLS    /    PAR %d"%[level,score(),par],16,BRASS)
	var moon = mid+Vector2(109,-149)
	dot(moon,34,Color("283f51"))
	dot(moon,25,Color("3c5669"))
	dot(moon,19,Color("ffdb91"))
	dot(moon+Vector2(-6,-5),16,Color("3c5669"))
	for j in 2:
		var y = mid.y-63+j*25
		for i in 11:
			var x = -14+i*39
			var tip = Vector2(x+25,y-34-28*cos(3*i+j))
			shape([Vector2(x-17,y),tip,Vector2(x+70,y)],Color("182c3e") if j==0 else Color("1d3647"))
		box(Rect2(0,y-1,390,33),Color("182c3e") if j==0 else Color("1d3647"),0)
	for i in 42:
		var p = Vector2((i*127)%380+5,mid.y-187+(83*i)%379)
		dot(p,1.1+sin(t+i)*0.6,Color("536276"))
	for i in 13:
		for x in 7:
			var p = Vector2i(x,i-x)
			if terrain.has(p): slab(p,terrain[p])
	if not done and (calm or turn<0 or t-stamp>=0.21):
		for i in 4:
			var next = roll(pose,i)
			if next!=pose:
				var pos = tile(tiles(next)[0])
				var pos2 = tile(tiles(next)[-1])
				var center = pos.lerp(pos2,0.5)
				if not target in tiles(next):
					diamond(center,Color("d3e8df"),0.2)
	prism()
	txt(195,h-164,"Roll upright onto gold" if level<5 else ("Wake the jade bridge" if level>=9 and not pose.w else "Cross cracks lying flat"),17)
	for i in 4:
		var x = 15+i*91
		var valid = roll(pose,i)!=pose
		var r = Rect2(x,h-139,85,57)
		buttons.append([r,"roll"+str(i)])
		box(r,Color("395367") if valid else Color("1d3041"),6)
		var d = Vector2(1 if i%2 else -1,1 if i>=2 else -1)
		var tip = r.get_center()+d*10
		var c = PAPER if valid else Color("879bad")
		line(tip,tip-d*20,c,3)
		line(tip,tip-Vector2(0,d.y*14),c,3)
		line(tip,tip-Vector2(d.x*14,0),c,3)

func action(id):
	if id is String and id.begins_with("roll"):
		play(int(id.right(1)))
	else: super.action(id)
