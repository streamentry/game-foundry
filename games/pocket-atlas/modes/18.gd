extends "res://scripts/play.gd"
func config():
	base=Color("181c24")
	pop=Color("b1f381")
	steps=["Hold inside the arena to move up.","Lift to stop at a safe line.","Red sliders knock you back one line.","Their shadows show the full route.","Reach the finish within six collisions.","Observe each rhythm before committing."]
func fresh():
	d={"y":550.0,"checkpoint":550,"fails":0,"waves":[]}
	for i in 5:d.waves.append([rng.randf_range(0,TAU),1.28+stage*0.065+i*0.12])
func hazard(i):
	return Vector2(200+sin(d.waves[i][0]+t*d.waves[i][1])*139,510-i*76)
func tick(dt):
	if not hold:return
	d.y-=dt*139
	for i in 5:
		var p=hazard(i)
		if abs(p.y-d.y)<21 and abs(p.x-200)<28:
			d.fails+=1
			d.y=d.checkpoint
			hold=false
			chime(190)
			if d.fails>=6:finish(false,"Six contacts · try again")
			return
		if d.y<p.y-32:d.checkpoint=mini(d.checkpoint,int(p.y-38))
	if d.y<=154:finish(true,"Crossed with %d contacts"%d.fails)
func show_board():
	txt(200,121,"FINISH      /      %d lives"%(6-d.fails),18,pop)
	line(Vector2(33,150),Vector2(367,150),pop,4)
	for i in 5:
		var p=hazard(i)
		rect(32,p.y-13,336,26,panel,12)
		for k in 14:dot(Vector2(43+k*24,p.y),1.5,SKY)
		for j in 5:dot(Vector2(200+sin(d.waves[i][0]+(t-j*0.045)*d.waves[i][1])*139,p.y),13-j*2,RED.darkened(j*0.12))
		line(Vector2(167,p.y+38),Vector2(233,p.y+38),pop,2)
	line(Vector2(200,550),Vector2(200,d.y),pop,3)
	dot(Vector2(200,d.y),12,pop)
	ring(Vector2(200,d.y),16,ink)
	rect(22,580,356,50,pop if hold else panel)
	txt(200,605,"Lift to stop" if hold else "Hold to move",18,base if hold else ink)
