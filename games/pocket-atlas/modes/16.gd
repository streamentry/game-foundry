extends "res://scripts/play.gd"
const CHALLENGES=[
["Tap the smallest number.",["49","8","11"],1,"Size on the page is a distraction."],
["Which word has four letters?",["THREE","FIVE","SEVEN"],1,"Count letters, not the value."],
["Tap the word below BLUE.",["BLUE","RED","GOLD"],1,"Position matters here."],
["Pick the last day alphabetically.",["Friday","Sunday","Wednesday"],2,"W follows F and S."],
["Tap the only word repeated.",["echo","quiet","echo"],0,"Either echo is correct."],
["Which weighs more?",["1 kg iron","1 kg wool","Neither"],2,"Each weighs one kilogram."],
["Two fathers and two sons. Fewest people?",["Three","Four","Five"],0,"Grandfather, father, son."],
["Tap the middle twice.",["Twice","Middle","Once"],1,"Two taps on the middle card."],
["Which is always ahead of you?",["Yesterday","Tomorrow","Today"],1,"Tomorrow never arrives as tomorrow."],
["Drag the sun below the horizon.",[],0,"The horizon is the lower line."],
["Remove one letter to make ONE.",["STONE","BONE","TWO"],1,"BONE without B is ONE."],
["Which direction does the arrow point?",["LEFT","RIGHT","UP"],0,"The arrow points left."]]
func config():
	base=Color("f6df81")
	ink=Color("29202d")
	pop=Color("572556")
	steps=["Read the exact question.","Tap the answer or follow the gesture.","A miss lets you retry freely.","Some cards test size, position or time.","Every solution has an explanation."]
func fresh():
	d={"p":Vector2(200,285),"twice":0,"attempts":0}
func down(p):
	if stage==10:hold=p.distance_to(d.p)<53
func drag(p):
	if stage==10:d.p=Vector2(clamp(p.x,50,350),clamp(p.y,210,555))
func up(_p):
	if stage==10 and d.p.y>474:finish(true,CHALLENGES[9][3])
func move(id):
	var row=CHALLENGES[stage-1]
	d.attempts+=1
	if stage==8 and id==1:
		d.twice+=1
		if d.twice==1:
			message("One more")
			return
	if id==row[2] or (stage==5 and id==2):finish(true,row[3])
	else:message("Read the question again")
func show_board():
	var row=CHALLENGES[stage-1]
	txt(200,170,row[0],21)
	if stage==10:
		line(Vector2(22,474),Vector2(378,474),ink,4)
		dot(d.p,42,Color("ef7045"))
		for i in 12:
			var v=Vector2.from_angle(i*PI/6)
			line(d.p+v*47,d.p+v*53,pop,3)
		return
	if stage==12:
		line(Vector2(260,239),Vector2(140,239),ink,8)
		poly([Vector2(120,239),Vector2(151,219),Vector2(151,259)],ink)
	else:txt(200,237,"?",50,pop)
	for i in 3:
		var y=290+97*i
		hit.append([Rect2(34,y,332,80),i])
		rect(34,y,332,80,pop)
		txt(200,y+40,row[1][i],[19,39,25][i] if stage==1 else 24,base)
