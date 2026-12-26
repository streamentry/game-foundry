extends "res://scripts/play.gd"
func config():
	base=Color("292029")
	pop=Color("ffba72")
	steps=["Make clockwork birds for the village.","Your mill cuts logs into parts.","The workshop builds one bird per part.","Tap Wind to advance one production tick.","Upgrade a slow workshop with coins.","The town runs while you are away","for up to ten minutes per visit."]
func fresh():
	d={"rates":[1,1,1],"stock":[0,0,0],"coins":3,"goal":27+stage*10,"timer":0.0,"stamp":Time.get_unix_time_from_system()}
func resume_game():
	var ticks=clampi(int(Time.get_unix_time_from_system()-d.stamp),0,600)
	if sheet=="Pause":
		for i in ticks:
			advance()
			if d.stock[2]>=d.goal:break
	d.stamp=Time.get_unix_time_from_system()
func advance():
	for i in [2,1,0]:
		var amount=d.rates[i] if i==0 else mini(d.rates[i],d.stock[i-1])
		if i>0:d.stock[i-1]-=amount
		d.stock[i]+=amount
		if i==2:d.coins+=amount
	d.stamp=Time.get_unix_time_from_system()
	if d.stock[2]>=d.goal:finish(true,"%d birds take flight"%d.stock[2])
func tick(dt):
	if d.stock[2]>=d.goal:
		finish(true,"The village filled the order")
		return
	d.timer+=dt
	if d.timer>=1:
		d.timer-=1
		advance()
func move(id):
	if id==3:advance()
	elif d.coins>=d.rates[id]*3:
		d.coins-=d.rates[id]*3
		d.rates[id]+=1
	else:message("Wait for more coins")
func show_board():
	txt(200,134,"%d / %d birds      ·      %d coins"%[d.stock[2],d.goal,d.coins],20,pop)
	bar(20,169,360,float(d.stock[2])/d.goal,pop)
	for i in 3:
		var y=247+i*112
		var p=Vector2(65,y)
		var c=[GOLD,SKY,MINT][i]
		if i<2:line(p,p+Vector2(0,112),panel,8)
		for k in 10:
			var a=Vector2.from_angle(t*(1 if i!=1 else -1)+TAU*k/10)
			line(p+a*25,p+a*35,c,9)
		dot(p,29,c)
		dot(p,21,base)
		txt(65,y,d.stock[i],17,c,43)
		txt(183,y-15,["Woodlot","Mill","Workshop"][i],19,ink,127)
		txt(183,y+14,"%d per tick"%d.rates[i],16,c,120)
		btn(263,y-25,121,"+1  ·  %d c"%(d.rates[i]*3),i)
	btn(20,561,360,"Wind the clock",3,true)
