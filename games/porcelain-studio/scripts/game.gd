extends "board.gd"

const PAINT = [Color("fff1d0"),Color("2255a3"),Color("db5937"),Color("2a8879"),Color("ecaf35")]
const MASKS = [3,21,7,9]
const NAMES = ["Ivory","Cobalt","Ember","Jade","Honey"]
var clay = []
var order = []
var mask = 3
var par = 0
var cached_level = -1
var stamp = -5.0
var just_painted = 0
var studio = []
var masks = []

func style():
	title = "Porcelain Studio"
	base = Color("f9e8d5")
	front = Color("442842")
	accent = Color("703450")
	primary = PAPER
	secondary = Color("ebcdbb")
	curve = 15
	end_word = "Kiln opened"
	guide = ["Match the small pot on the left.","Pick a stencil below the pots.","The dark bars are open bands.","Shift the stencil up or down.","Tap a glaze to paint open bands.","Later layers cover earlier colors.","Ivory can restore bare porcelain.","Match all six bands to fire the pot.","Visit Shelf to see finished work."]

func shift_mask(m):
	return ((m<<1)&63)|(m>>5)

func available(n):
	var result = []
	for index in (2 if n<5 else (3 if n<13 else 4)):
		var m = MASKS[index]
		for i in 6:
			if m not in result: result.append(m)
			m = shift_mask(m)
	return result

func glaze(v,m,c):
	var out = v.duplicate()
	for j in 6:
		if m&(1<<j): out[j]=c
	return out

# Work backwards. A possible final stroke has one target color across
# its still-visible bands. Earlier layers can ignore covered bands.
func plan(source,target,allowed):
	var queue = [63]
	var paths = {63:[]}
	while queue.size():
		var left = queue.pop_front()
		var correct = true
		for j in 6:
			if (left&(1<<j)) and source[j]!=target[j]:
				correct=false
		if correct: return paths[left]
		for m in allowed:
			var rest = left & ~m
			if paths.has(rest): continue
			var color = -1
			var works = true
			for j in 6:
				if (left & m & (1<<j)):
					if color!=-1 and color!=target[j]:
						works=false
						break
					color=target[j]
			if works:
				paths[rest]=[[m,color]]+paths[left]
				queue.append(rest)
	return []

# Fixed commissions selected by breadth-first enumeration of six-band patterns.
const DESIGNS = [
	[0, 4, 4, 0, 2, 2],
	[0, 2, 2, 4, 0, 4],
	[3, 0, 3, 4, 3, 0],
	[0, 3, 3, 0, 4, 4],
	[4, 3, 3, 0, 0, 4],
	[0, 3, 1, 1, 1, 0],
	[3, 3, 0, 2, 4, 4],
	[1, 3, 3, 3, 0, 2],
	[2, 1, 4, 4, 0, 2],
	[0, 3, 1, 1, 1, 2],
	[1, 2, 2, 4, 4, 1],
	[4, 3, 3, 0, 4, 2],
	[3, 2, 1, 1, 1, 4],
	[1, 4, 0, 3, 3, 2],
	[2, 1, 2, 4, 1, 3],
	[4, 4, 3, 2, 2, 1],
	[1, 3, 3, 4, 0, 3],
	[1, 1, 4, 1, 4, 2],
	[1, 4, 1, 1, 2, 3],
	[3, 1, 4, 2, 0, 0],
	[4, 1, 3, 2, 0, 0],
	[3, 0, 1, 2, 0, 4],
	[4, 3, 3, 2, 3, 1],
	[1, 4, 4, 3, 4, 2],
]

func commission(n):
	return DESIGNS[n-1]

func setup():
	clay = [0,0,0,0,0,0]
	mask = 3
	stamp = -5
	masks = available(level)
	if cached_level==level: return
	while studio.size()<level:
		studio.append(commission(studio.size()+1))
	order = studio[level-1]
	par = plan(clay,order,masks).size()
	cached_level=level

func apply_move(a):
	if a[0] not in masks or a[1]<0 or a[1]>=5: return false
	var next = glaze(clay,a[0],a[1])
	if clay==next:
		say("Those bands already match this glaze")
		return false
	mask = a[0]
	just_painted = mask
	stamp = t
	clay = next
	return true

func cleared():
	stamp = -5

func solved():
	return clay==order

func suggestion():
	var steps = plan(clay,order,masks)
	return steps.front() if steps.size() else "back"

func action(id):
	if id is String and id.begins_with("mask"):
		mask = MASKS[int(id.right(1))]
		beep(420)
	elif id is String and (id=="up" or id=="down"):
		for i in (5 if id=="up" else 1):
			mask = shift_mask(mask)
		beep(540)
	elif id is String and id.begins_with("paint"):
		play([mask,int(id.right(1))])
	else: super.action(id)

func width_at(u,n):
	var neck = 0.43+0.12*(n%3)
	var shoulder = 0.65+0.3*sin(PI*u)
	if u<0.23: return lerpf(neck,shoulder,smoothstep(0.06,0.23,u))
	return shoulder-0.18*smoothstep(0.78,1.0,u)

func vessel(origin,scale_factor,bands,n,working=false):
	var s = scale_factor
	var ink = Color("5d3741")
	var top = origin-Vector2(0,108*s)
	var base_width = width_at(1,n)*86*s
	box(Rect2(origin.x-base_width,origin.y+106*s,2*base_width,9*s),ink,3)
	for i in 6:
		var c = PAINT[bands[i]]
		if working and not calm and (1<<i)&just_painted:
			c=c.lightened(clampf(1-(t-stamp)*3,0,1)*0.5)
		var y = top.y+36*s*i
		for k in 6:
			var u = (6*i+k)/36.0
			var w = 86*s*width_at(u,n)
			var b = 86*s*width_at(u+1.0/36,n)
			var yy = y+k*6*s
			for part in [[-1.0,1.0,c.darkened(0.22)],[-0.92,0.78,c],[-0.69,-0.49,c.lightened(0.23)]]:
				shape([Vector2(origin.x+w*part[0],yy),Vector2(origin.x+w*part[1],yy),Vector2(origin.x+b*part[1],yy+6*s+0.55),Vector2(origin.x+b*part[0],yy+6*s+0.55)],part[2])
		var w = 86*s*width_at((i+0.5)/6.0,n)
		var center = Vector2(origin.x,y+18*s)
		var motif = ink if bands[i] in [0,4] else PAPER
		for j in range(-1,2):
			var a = center+Vector2(j*w*0.48,0)
			match bands[i]:
				1: ring(a,6*s,motif,1.9*s)
				2:
					for signum in [-1,1]:
						line(a-Vector2(0,6*s),a+Vector2(signum*6*s,5*s),motif,2*s)
				3:
					for k in 4: dot(a+Vector2.from_angle(k*PI/2)*5*s,2.7*s,motif)
				4: shape([a+Vector2(0,-7*s),a+Vector2(5*s,0),a+Vector2(0,7*s),a-Vector2(5*s,0)],motif)
		if working and mask&(1<<i):
			var p = Vector2(origin.x+95,y+18)
			shape([p-Vector2(10,0),p+Vector2(2,-6),p+Vector2(2,6)],accent)
			line(center-Vector2(w*0.82,13*s),center+Vector2(w*0.82,-13*s),Color("80533d"),1.5)
	var rim = width_at(0,n)*86*s
	box(Rect2(origin.x-rim-3*s,top.y-4*s,rim*2+6*s,8*s),ink,3)

func board():
	var cy = mid.y-91
	txt(195,86,"COMMISSION %02d   /   %d coats   /   par %d"%[level,score(),par],16)
	box(Rect2(12,cy-150,142,292),Color("efd2b8"),70)
	box(Rect2(159,cy-150,219,292),Color("f1d7c0"),100)
	vessel(Vector2(83,cy+9),0.72,order,level)
	vessel(Vector2(265,cy),1.0,clay,level,true)
	txt(82,cy+119,"Model",17,front,120)
	txt(266,cy+128,"Your pot",17,front,170)
	var y = mid.y+70
	btn(12,y,63,"Up","up")
	btn(313,y,65,"Down","down")
	for i in 4:
		var x = 82+i*57
		var active = MASKS[i] in masks
		var m = MASKS[i]
		var chosen = false
		for j in 6:
			if m==mask: chosen=true
			m=shift_mask(m)
		var rect = Rect2(x,y,53,49)
		box(rect,Color("e2ad84") if chosen else secondary,8)
		if not active:
			txt(x+26,y+24,"Lv5" if i==2 else "Lv13",16,front,50)
			continue
		buttons.append([rect,"mask"+str(i)])
		for j in 6:
			var on = (mask if chosen else m)&(1<<j)
			line(Vector2(x+11,y+7+j*7),Vector2(x+42,y+7+j*7),front if on else PAPER,4)
	txt(195,y+74,"Pick a stencil, then tap a glaze",16)
	for i in 5:
		var x = 47+i*74
		var p = Vector2(x,y+115)
		buttons.append([Rect2(x-32,p.y-28,64,74),"paint"+str(i)])
		dot(p,23,front)
		dot(p,21,PAINT[i])
		dot(p-Vector2(8,9),4,PAINT[i].lightened(0.55))
		match i:
			1: ring(p,7,PAPER,2)
			2:
				line(p-Vector2(0,7),p+Vector2(7,6),PAPER,2)
				line(p-Vector2(0,7),p+Vector2(-7,6),PAPER,2)
			3:
				for j in 4: dot(p+Vector2.from_angle(j*PI/2)*6,3,PAPER)
			4: shape([p+Vector2(0,-9),p+Vector2(6,0),p+Vector2(0,9),p-Vector2(6,0)],front)
		txt(x,p.y+37,NAMES[i],16,front,72)
	btn(117,h-120,156,"Shelf  ·  %d"%best.size(),"Shelf")

func menu():
	if panel!="Shelf":
		super.menu()
		return
	buttons.clear()
	box(Rect2(0,0,390,h),base,0)
	txt(195,40,"The collection",27)
	while studio.size()<best.size():
		studio.append(commission(studio.size()+1))
	for i in 24:
		var p = Vector2(55+(i%4)*93,97+floori(i/4.0)*(h-180)/6.0)
		if best.has(i+1):
			vessel(p,0.31,studio[i],i+1)
		else:
			txt(p.x,p.y,str(i+1),16,front,70)
		line(p+Vector2(-44,38),p+Vector2(44,38),front,2)
	btn(40,h-70,310,"Back to the wheel","close",true)
