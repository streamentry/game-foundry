extends "res://scripts/play.gd"
func config():
	base=Color("103447")
	pop=GOLD
	steps=["Break the rival island in three hits.","Tap the sky to aim or adjust below.","The dotted arc includes the wind.","Aim at a flag or the bank beneath it.","In solo play the rival learns to aim.","Choose two players before firing.","Pass the device after each shot."]
func fresh():
	d={"hp":[3,3],"side":0,"duo":false,"wind":((stage*7)%13-6)*5,"angle":44,"power":315,"shot":false,"shots":0,"track":[],"delay":0.0,"pits":[]}
func pos(side):
	return Vector2(54+292*side,386-16*(d.hp[side]-1)-side*(stage%4)*16)
func arc(u):
	var a=deg_to_rad(d.angle)
	var dir=1-2*d.side
	return pos(d.side)+Vector2(dir*(d.power*cos(a)*u)+0.5*d.wind*u*u,220*u*u-d.power*sin(a)*u)
func fire():
	d.shot=true
	d.clock=0.0
	d.track=[]
	d.shots+=1
func move(id):
	if d.shot or d.delay>0:return
	match id:
		0: d.angle=maxi(15,d.angle-3)
		1: d.angle=mini(75,d.angle+3)
		2: d.power=maxi(225,d.power-10)
		3: d.power=mini(455,d.power+10)
		4: fire()
		5:
			if d.shots==0:d.duo=not d.duo
func down(p):
	if d.shot or d.delay>0 or p.y>470:return
	var v=p-pos(d.side)
	d.angle=clampi(roundi(rad_to_deg(atan2(-v.y,abs(v.x)))),15,75)
func tick(dt):
	if d.delay>0:
		d.delay-=dt
		if d.delay<=0: fire()
	if not d.shot:return
	d.clock+=dt
	var p=arc(d.clock)
	d.track.append(p)
	var other=1-d.side
	var q=pos(other)
	var strike=p.distance_to(q)<24 or (abs(p.x-q.x)<43 and p.y>q.y+16 and p.y<439)
	if strike or p.y>440 or p.x<0 or p.x>400:
		d.shot=false
		if strike:
			d.hp[other]-=1
			d.pits.append(p)
			chime(175)
			if d.hp[other]==0:
				finish(d.duo or d.side==0,("West" if d.side==0 else "East")+" wins in %d shots"%d.shots)
				return
		d.side=other
		if other==1 and not d.duo:
			d.human=[d.angle,d.power]
			d.angle=44
			d.power=355+d.wind*0.6+(60-stage*3)*(-1 if d.shots%4==1 else 1)
			d.delay=0.72
		elif not d.duo:
			d.angle=d.human[0]
			d.power=d.human[1]
func show_board():
	txt(200,130,"Wind %+d    ·    %s fires"%[d.wind,"West" if d.side==0 else "East"])
	dot(Vector2(280,230),52,GOLD)
	for i in 6:
		var p=Vector2(15+fmod(80*i+t*8,390),184+i*31)
		line(p,p+Vector2(27,0),Color("77afbb"),3)
	rect(0,424,400,48,Color("197789"),0)
	for i in 18:
		var p=Vector2(8+i*23,434+sin(i+t*3)*5)
		line(p,p+Vector2(14,0),MINT,2)
	for i in 2:
		var p=pos(i)
		var color=MINT if i==0 else RED
		rect(p.x-46,p.y+17,92,435-p.y,Color("ba7443"),12)
		rect(p.x-49,p.y+13,98,14,color,6)
		line(p,p-Vector2(0,51),ink,3)
		poly([p-Vector2(0,51),p+Vector2(27,-41),p-Vector2(0,31)],color)
		dot(p,14,color)
		for j in d.hp[i]:dot(Vector2(p.x-15+j*15,407),5,IVORY)
	for p in d.pits:dot(p,9,base)
	for p in d.track:
		if p.y>157:dot(p,2,RED)
	if d.shot:dot(d.track.back() if d.track.size() else pos(d.side),6,IVORY)
	else:
		for i in 30:
			var p=arc(i*0.035)
			if p.y>153 and p.y<430:dot(p,3,GOLD)
	txt(103,468,"Angle",16)
	txt(295,468,"Power",16)
	btn(14,488,48,"−",0)
	txt(104,513,str(d.angle)+"°",18,ink,75)
	btn(146,488,48,"+",1)
	btn(206,488,48,"−",2)
	txt(296,513,str(int(d.power)),18,ink,75)
	btn(338,488,48,"+",3)
	if not d.shots:btn(14,559,153,"2 players" if d.duo else "Solo",5)
	else:txt(90,584,"Local duel" if d.duo else "Vs CPU",17)
	btn(177,559,209,"Fire" if not d.shot else "In flight",4,true)
