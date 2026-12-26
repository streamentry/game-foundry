extends "res://scripts/play.gd"
func config():
	base=Color("18142e")
	pop=LILAC
	steps=["Align equal values on a spoke.","Tap the left or right of a ring to turn.","Press Fuse to merge toward the hub.","Each tile merges once per turn.","A new 2 or 4 arrives after a fusion.","Lift cycles alternate spokes outward.","Reach the target before turns run out."]
func fresh():
	d={"rings":[],"turns":24+stage*2,"goal":16 if stage<5 else (32 if stage<10 else 64),"last":[]}
	for i in 3:
		var row=[]
		for j in 8:row.append([2,4,8][rng.randi_range(0,2)])
		d.rings.append(row)
func shift_row(i,k):
	if k>0:d.rings[i].push_front(d.rings[i].pop_back())
	else:d.rings[i].append(d.rings[i].pop_front())
func down(p):
	var v=p-Vector2(200,340)
	if v.length()<41:move(6)
	elif v.length()<=183:move(clampi(roundi((v.length()-63)/53),0,2)*2+int(v.x>=0))
func move(id):
	if id==7:
		for j in range(0,8,2):
			var temp=d.rings[2][j]
			d.rings[2][j]=d.rings[1][j]
			d.rings[1][j]=d.rings[0][j]
			d.rings[0][j]=temp
		return
	if id<6:
		shift_row(floori(id/2.0),id%2*2-1)
		return
	d.last=d.rings.duplicate(true)
	var changed=false
	var slots=[]
	var reached=false
	for j in 8:
		var col=[]
		for i in 3:
			if d.rings[i][j]>0:col.append(d.rings[i][j])
		for k in range(col.size()-1):
			if col[k]==col[k+1]:
				col[k]*=2
				col.remove_at(k+1)
				changed=true
				if col[k]>=d.goal:reached=true
				break
		for i in 3:
			d.rings[i][j]=col[i] if i<col.size() else 0
			if i>=col.size():slots.append([i,j])
	if reached:
		finish(true,"Made a %d tile"%d.goal)
		return
	if not changed:
		message("Rotate or lift alternate spokes")
		return
	d.turns-=1
	for i in mini(slots.size(),3):
		var p=slots.pop_at(rng.randi_range(0,slots.size()-1))
		d.rings[p[0]][p[1]]=2 if rng.randf()<0.6 else 4
	if d.turns<=0:finish(false,"Out of fusions")
	chime(750)
func show_board():
	txt(200,128,"Target %d     ·     %d fusions left"%[d.goal,d.turns],19)
	var center=Vector2(200,340)
	for i in 3:
		var radius=63+i*53
		ring(center,radius,panel,15)
		for j in 8:
			var p=center+Vector2.from_angle(j*PI/4)*radius
			var n=d.rings[i][j]
			dot(p,22,{0:panel,2:SKY,4:MINT,8:GOLD,16:RED,32:LILAC,64:IVORY}.get(n,GOLD))
			if n:txt(p.x,p.y,n,18,NIGHT,42)
	dot(center,33,pop)
	txt(200,340,"Fuse",18,NIGHT,64)
	txt(200,556,"Turn a ring by tapping either side",17)
	btn(18,583,121,"Lift",7)
	btn(148,583,234,"Fuse toward center",6,true)
