extends "res://scripts/play.gd"
func config():
	base=Color("e4f1f0")
	ink=Color("19415a")
	pop=Color("b94627")
	steps=["Tune the nose angle and wing fold.","Launch, then tap the sky for lift.","Each flight has two lift taps.","Cross the target before touching grass.","A dotted ghost records the last flight.","Try another fold to go farther."]
func fresh():
	d={"angle":30,"wing":2,"x":0.0,"y":32.0,"air":false,"goal":114+stage*12,"best":0,"path":[],"ghost":[],"lift":2}
func launch():
	d.ghost=d.path
	d.path=[]
	d.x=0.0
	d.y=32.0
	d.air=true
	d.lift=2
	d.v=Vector2.from_angle(deg_to_rad(d.angle))*(47-d.wing*2)
func move(id):
	if d.air:
		if id==4 and d.lift>0:
			d.v.y+=12
			d.lift-=1
		return
	match id:
		0:d.angle=maxi(10,d.angle-5)
		1:d.angle=mini(65,d.angle+5)
		2:d.wing=maxi(1,d.wing-1)
		3:d.wing=mini(5,d.wing+1)
		4:launch()
func down(_p):
	if d.air:move(4)
func tick(dt):
	if not d.air:return
	var k=dt*2.0
	d.v.y-=(11-1.15*d.wing)*k
	d.v.x*=1-k*0.024*d.wing
	d.x+=d.v.x*k
	d.y+=d.v.y*k
	d.path.append(Vector2(d.x,d.y))
	if d.y<0 or d.x>=d.goal:
		d.air=false
		d.best=maxi(d.best,int(d.x))
		if d.x>=d.goal:finish(true,"Cleared %d metres"%d.goal)
		else:message("Landed at %d m · try another fold"%int(d.x))
func sky(v):
	return Vector2(28+340*v.x/d.goal,maxf(165,439-1.18*v.y))
func show_board():
	txt(200,129,"Goal %d m   ·   Best %d m"%[d.goal,d.best])
	dot(Vector2(90,222),45,Color("ffcd71"))
	for i in 6:
		var x=i*78
		poly([Vector2(x-104,446),Vector2(x,360-(i%3)*27),Vector2(x+104,446)],Color("9ccac4"))
	line(Vector2(368,240),Vector2(368,446),ink,3)
	poly([Vector2(368,240),Vector2(328,252),Vector2(368,265)],pop)
	for i in range(0,d.ghost.size(),5):dot(sky(d.ghost[i]),2,Color("7999a5"))
	for i in range(0,d.path.size(),3):dot(sky(d.path[i]),2,pop)
	var p=sky(Vector2(d.x,d.y))
	p.y=maxf(p.y,163)
	var a=-d.v.angle() if d.air else -deg_to_rad(d.angle)
	var v=Vector2.from_angle(a)
	var b=v.orthogonal()
	poly([p+22*v,p-15*v+b*13,p-8*v,p-13*v-11*b],ink)
	poly([p+22*v,p-8*v,p-13*v-11*b],pop)
	btn(12,483,52,"−",0)
	txt(103,508,str(d.angle)+"°")
	btn(144,483,50,"+",1)
	btn(206,483,50,"−",2)
	txt(297,508,"Fold "+str(d.wing),16)
	btn(338,483,50,"+",3)
	btn(14,563,372,"Lift  ·  %d"%d.lift if d.air else "Launch",4,true)
