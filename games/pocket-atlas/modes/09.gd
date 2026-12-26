extends "res://scripts/play.gd"
func config():
	base=Color("192840")
	pop=Color("facc89")
	steps=["Drag across the valley to lay a rail.","Run the marble through each hoop.","Earn speed downhill. Climbing costs it.","A dashed path records the last attempt.","Tap a missed hoop to snap the rail there.","Reach the flag before the marble stalls."]
func fresh():
	d={"track":[],"gates":[],"run":false,"x":0.0,"speed":0.0,"index":0,"last":[],"tries":0}
	for i in 13:d.track.append(220+i*20)
	for i in range(2,12,3 if stage<6 else 2):
		d.gates.append(Vector2(i,235+i*19+rng.randi_range(-56,56)))
func at(x):
	var i=mini(11,int(x))
	return Vector2(20+x*30,lerpf(d.track[i],d.track[i+1],x-i))
func down(p):
	d.erase("last_node")
	drag(p)
func drag(p):
	if d.run or p.y<160 or p.y>537:return
	var i=clampi(roundi((p.x-20)/30),1,11)
	var y=clampf(p.y,185,515)
	if hold and d.has("last_node"):
		var old=d.last_node
		for k in range(mini(i,old)+1,maxi(i,old)):
			d.track[k]=lerpf(d.track[old],y,float(k-old)/(i-old))
	d.last_node=i
	d.track[i]=y
	d.x=0
	d.index=0
func move(id):
	if id==0:
		d.last=d.track.duplicate()
		d.run=false
		d.x=0
		d.index=0
		for i in 13:d.track[i]=220+i*20
	else:
		d.x=0.0
		d.speed=1.9
		d.run=true
		d.index=0
		d.tries+=1
func tick(dt):
	if not d.run:return
	var old=d.x
	d.x=minf(12,d.x+dt*d.speed)
	d.speed=sqrt(maxf(0,3.61+(at(d.x).y-220)*0.07))
	if d.index<d.gates.size():
		var q=d.gates[d.index]
		if old<q.x and d.x>=q.x:
			if abs(at(q.x).y-q.y)>23-stage*0.6:
				message("Missed hoop %d"%(d.index+1))
				d.run=false
				d.last=d.track.duplicate()
				return
			d.index+=1
			chime(510+d.index*70)
	if d.speed<0.15:
		d.run=false
		message("Stalled · lower this climb")
	if d.x>=12:finish(true,"All hoops · %d runs"%d.tries)
func show_board():
	stars()
	txt(200,130,"%d / %d hoops    ·    %d runs"%[d.index,d.gates.size(),d.tries])
	dot(Vector2(315,208),36,pop)
	for i in 7:
		var x=i*68
		poly([Vector2(x-88,520),Vector2(x,285+(i*59)%125),Vector2(x+88,520)],Color("284762"))
	for i in 12:
		line(at(i),at(i+1),SKY,5)
		if d.last.size():
			for j in 4:dot(Vector2(20+i*30+j*7.5,lerpf(d.last[i],d.last[i+1],j/4.0)),2,RED)
		dot(at(i),5,IVORY)
	for i in d.gates.size():
		var q=d.gates[i]
		ring(Vector2(20+q.x*30,q.y),23-stage*0.6,MINT if i<d.index else GOLD,4)
	line(at(12),at(12)-Vector2(0,50),IVORY,3)
	poly([at(12)-Vector2(0,50),at(12)-Vector2(27,40),at(12)-Vector2(0,32)],RED)
	dot(at(d.x),11,RED)
	txt(200,547,"Drag the blue rail through the hoops",17)
	btn(12,580,130,"Clear",0)
	btn(152,580,236,"Run marble",1,true)
