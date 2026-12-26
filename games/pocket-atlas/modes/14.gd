extends "res://scripts/play.gd"
const ROUTE=[Vector2(0,231),Vector2(330,231),Vector2(330,353),Vector2(70,353),Vector2(70,475),Vector2(400,475)]
const PLOTS=[Vector2(90,169),Vector2(215,169),Vector2(150,293),Vector2(258,293),Vector2(142,413),Vector2(244,413),Vector2(300,534)]
func config():
	base=Color("152d24")
	pop=Color("ffd175")
	steps=["Stop beetles from reaching the orchard.","Select a plant then tap a round plot.","Thorns shoot. Mint slows beetles.","Clovers double nearby thorn damage.","Tap a plant again to remove it.","Plant between waves. Survive three.","Two beetles can get through."]
func fresh():
	d={"beds":[-1,-1,-1,-1,-1,-1,-1],"kind":0,"wave":0,"bugs":[],"timer":0.0,"health":3,"active":false,"rays":[]}
func point(distance):
	for i in 5:
		var v=ROUTE[i+1]-ROUTE[i]
		if distance<v.length():return ROUTE[i]+v.normalized()*distance
		distance-=v.length()
	return ROUTE.back()
func money():
	return 4+d.wave-d.beds.size()+d.beds.count(-1)
func down(p):
	if d.active:return
	for i in 7:
		if p.distance_to(PLOTS[i])<32:
			if d.beds[i]>=0:d.beds[i]=-1
			elif money()>0:d.beds[i]=d.kind
			else:message("Remove a plant first")
func move(id):
	if d.active:return
	if id<3:d.kind=id
	else:
		if 0 not in d.beds:
			message("Plant at least one thorn")
			return
		d.active=true
		d.wave+=1
		for i in 4+d.wave:
			d.bugs.append([float(-i*92),float(5+d.wave*2+stage)])
func near(p,kind,r):
	for i in 7:
		if d.beds[i]==kind and p.distance_to(PLOTS[i])<=r:return true
	return false
func tick(dt):
	if not d.active:return
	d.timer+=dt
	for bug in d.bugs:
		var slow=near(point(bug[0]),1,121)
		bug[0]+=dt*(87+stage*3)*(0.48 if slow else 1)
	if d.timer>=0.21:
		d.timer=0
		d.rays=[]
		for i in 7:
			if d.beds[i]!=0:continue
			for bug in d.bugs:
				var p=point(bug[0])
				if bug[0]>=0 and bug[1]>0 and PLOTS[i].distance_to(p)<133:
					bug[1]-=2 if near(PLOTS[i],2,160) else 1
					d.rays.append([PLOTS[i],p])
					break
	for bug in d.bugs.duplicate():
		if bug[1]<=0:d.bugs.erase(bug)
		elif bug[0]>=1164:
			d.bugs.erase(bug)
			d.health-=1
			if d.health<=0:
				finish(false,"The orchard needs more thorns")
				return
	if d.bugs.is_empty():
		d.active=false
		d.rays=[]
		if d.wave==3:finish(true,"Harvest saved · %d hearts"%d.health)
func show_board():
	txt(200,120,"Seeds %d    ·    Wave %d/3    ·    Lives %d"%[money(),d.wave,d.health],17)
	for j in 5:line(ROUTE[j],ROUTE[j+1],Color("825a39"),32)
	for j in 32:
		var leaf=point(j*36)
		dot(leaf,2,GOLD)
	if not d.active:
		for i in 7:
			if d.beds[i]>=0: ring(PLOTS[i],133 if d.beds[i]==0 else 121,Color(0.6,0.88,0.6,0.12),1)
	for i in 7:
		var p=PLOTS[i]
		dot(p,27,panel)
		ring(p,26,MINT)
		if d.beds[i]<0:txt(p.x,p.y,"+")
		else:
			var c=[RED,SKY,GOLD][d.beds[i]]
			for j in 5:dot(p+Vector2.from_angle(j*TAU/5)*14,8,c)
			dot(p,10,c)
			txt(p.x,p.y,["T","M","C"][d.beds[i]],16,NIGHT)
	for ray in d.rays:line(ray[0],ray[1],GOLD,2)
	for bug in d.bugs:
		if bug[0]<0:continue
		var p=point(bug[0])
		dot(p,14,RED)
		line(p-Vector2(0,12),p+Vector2(0,12),NIGHT,2)
		bar(p.x-16,p.y-24,32,bug[1]/(5+d.wave*2+stage),MINT)
	for i in 3:btn(10+i*92,575,87,["Thorn","Mint","Clover"][i],i,d.kind==i)
	btn(287,575,103,"Wave" if not d.active else "Active",3,not d.active)
