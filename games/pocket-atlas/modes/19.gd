extends "res://scripts/play.gd"
func config():
	base=Color("2d2146")
	pop=Color("ffd096")
	steps=["Tap the skyline to start the run.","Jump once before each gap.","A gold line marks a good takeoff.","Land on the next roof before jumping.","The route repeats on every retry.","A different daily route is optional."]
func fresh():
	d={"x":30.0,"y":0.0,"v":0.0,"run":false,"roofs":[],"daily":false}
	generate()
func generate():
	d.roofs=[]
	var x=0
	for i in 6+stage:
		var w=rng.randi_range(147,236)
		d.roofs.append([x,x+w])
		x+=w+rng.randi_range(44,72)
func retry():
	var daily=d.daily
	reset(stage)
	if daily:move(1)
func command(id):
	if id is String and id=="again":
		retry()
		save()
	else:super.command(id)
func move(id):
	if id==1 and not d.run:
		d.daily=not d.daily
		rng.seed=stage*377+777+(floori(Time.get_unix_time_from_system()/86400) if d.daily else 0)
		generate()
		return
	if not d.run:d.run=true
	elif d.y<=0.01:
		d.v=318
		chime(580)
func down(_p):move(0)
func tick(dt):
	if not d.run:return
	d.x+=dt*(141+stage*4)
	d.v-=762*dt
	d.y+=d.v*dt
	if d.y<=0:
		d.y=0.0
		d.v=0.0
		var safe=false
		for r in d.roofs:
			if d.x>=r[0] and d.x<=r[1]:safe=true
		if not safe:
			finish(false,"Missed a roof at %d m"%int(d.x/10))
			return
	if d.x>=d.roofs[-1][0]+15:finish(true,"Across %d rooftops"%d.roofs.size())
func show_board():
	txt(200,133,"%d m    /    %d m"%[int(d.x/10),int(d.roofs[-1][0]/10)])
	dot(Vector2(286,265),66,pop)
	for layer in 2:
		for i in 12:
			var x=fposmod(i*56-d.x*(0.08+layer*0.15),672)-70
			var y=270+layer*55+sin(i*43+layer)*58
			var tint=Color("805179") if not layer else Color("523863")
			rect(x,y,54,513-y,tint,1)
			for j in 4:rect(x+8+(j%2)*24,y+11+int(j/2)*24,10,13,pop.darkened(0.45),1)
	for r in d.roofs:
		var x=r[0]-d.x+90
		var w=r[1]-r[0]
		if x>400 or x+w<0:continue
		rect(x,437,w,93,NIGHT,0)
		line(Vector2(x,437),Vector2(x+w,437),ink,3)
		line(Vector2(x+w-30,437),Vector2(x+w-15,437),GOLD,8)
	var p=Vector2(90,409-d.y)
	dot(p-Vector2(0,10),9,IVORY)
	line(p,p+Vector2(-3,14),IVORY,8)
	for side in [-1,1]:
		line(p+Vector2(-3,14),p+Vector2(side*11*cos(d.x/7),26),IVORY,4)
		line(p,p+Vector2(side*14,8),IVORY,3)
	line(p,p-Vector2(27,5+sin(t*6)*4),RED,5)
	bar(22,550,356,d.x/d.roofs[-1][0],pop)
	if d.run:txt(96,602,"Daily" if d.daily else "Standard",17)
	else:btn(12,577,161,"Daily" if d.daily else "Standard",1)
	btn(184,577,204,"Jump" if d.run else "Run",0,true)
