extends "res://scripts/play.gd"
func config():
	base=Color("11112a")
	pop=Color("84f8ff")
	steps=["Rotate your ship around the tunnel.","Cross each gate in the bright gap.","Read the next opening in the center.","Tap the left or right half to steer.","A collision costs one shield.","Finish with at least one shield."]
func fresh():
	d={"lane":0,"next":0,"walls":[],"phase":0.0,"run":false,"hp":3}
	var index=0
	for i in 8+stage:
		index=posmod(index+rng.randi_range(1,2)*(1 if rng.randf()>0.5 else -1),8)
		d.walls.append(index)
func move(id):
	if id==2:d.run=not d.run
	else:d.lane=posmod(d.lane+(-1 if id==0 else 1),8)
func down(p):move(int(p.x>200))
func tick(dt):
	if not d.run:return
	d.phase+=dt/(1.53-stage*0.053)
	if d.phase>=1:
		if d.lane!=d.walls[d.next]:
			d.hp-=1
			if d.hp==0:
				finish(false,"Shield lost at gate %d"%(d.next+1))
				return
		else:chime(760)
		d.phase-=1
		d.next+=1
		if d.next>=d.walls.size():finish(true,"All gates crossed")
func ray(i):return Vector2.from_angle(PI/2+i*PI/4)
func show_board():
	txt(200,132,"Gate %d / %d     ·     Shield %d"%[mini(d.next+1,d.walls.size()),d.walls.size(),d.hp])
	for i in 8:line(C+ray(i+0.5)*23,C+ray(i+0.5)*186,panel,3)
	for j in range(4,-1,-1):
		if d.next+j>=d.walls.size():continue
		var r=22+145*pow((5-j+d.phase)/6.0,6)
		var gap=d.walls[d.next+j]
		for i in 8:
			var a=C+ray(i-0.46)*r
			var b=C+ray(i+0.46)*r
			if i!=gap:line(a,b,Color("985aef") if j==0 else panel,5 if j==0 else 3)
			elif j==0:
				dot(a,5,pop)
				dot(b,5,pop)
				ring(C+ray(i)*148,15,MINT)
	var p=C+ray(d.lane)*164
	poly([p-ray(d.lane)*15,p+ray(d.lane+1)*15,p+ray(d.lane-1)*15],GOLD)
	txt(200,551,"Steer the gold ship into the ring",17)
	btn(12,581,112,"Left",0)
	btn(134,581,132,"Hold" if d.run else "Start",2,true)
	btn(276,581,112,"Right",1)
