extends "res://scripts/play.gd"
const ITEMS=["Stone","Wood","Water","Fire","Tool","Plank","Raft","Ash","Clay","Brick","House","Wheel","Mill","Paper","Ink","Library"]
const RECIPES=[[0,1],[1,4],[2,5],[1,3],[2,7],[3,8],[5,9],[4,5],[2,11],[2,12],[7,13],[10,13]]
func config():
	base=Color("172e29")
	pop=MINT
	steps=["Choose two resources to combine.","A discovery adds a new piece of town.","Each stage asks for a new invention.","Earlier inventions stay available.","Reveal gives you one ingredient.","These recipes are playful abstractions."]
func fresh():
	d={"first":-1,"tries":0,"clue":false}
func move(id):
	if id==99:
		d.clue=true
	elif d.first==-1:d.first=id
	elif d.first==id:d.first=-1
	else:
		d.tries+=1
		var pair=[d.first,id]
		pair.sort()
		d.first=-1
		if pair==RECIPES[stage-1]:
			finish(true,"%s discovered · %d tries"%[ITEMS[stage+3],d.tries])
		elif pair in RECIPES and RECIPES.find(pair)<stage-1:message("Already known: "+ITEMS[RECIPES.find(pair)+4])
		else:message("Try a different pairing")
func show_board():
	dot(Vector2(315,182),36,GOLD)
	for i in 5:
		poly([Vector2(i*96-100,274),Vector2(i*96,170+i%3*17),Vector2(i*96+100,274)],Color("35665a"))
	rect(0,255,400,39,Color("54a7a0"),0)
	for i in stage:
		var p=Vector2(26+i*31,255)
		var size=20+(i%3)*9
		rect(p.x-12,p.y-size,24,size,IVORY,1)
		poly([p+Vector2(-16,-size),p+Vector2(0,-size-18),p+Vector2(16,-size)],RED if i%2 else GOLD)
		rect(p.x-4,p.y-14,8,14,base,1)
		line(p+Vector2(-10,12),p+Vector2(7,12+sin(t+i)*4),MINT)
	if stage>=6:
		poly([Vector2(190,276),Vector2(246,276),Vector2(233,286),Vector2(198,286)],GOLD)
		poly([Vector2(213,273),Vector2(213,240),Vector2(235,273)],IVORY)
	if stage>=9:
		ring(Vector2(61,236),26,base,5)
		for i in 8:line(Vector2(61,236),Vector2(61,236)+Vector2.from_angle(t*0.6+i*PI/4)*26,base,3)
	txt(200,129,"Invent  "+ITEMS[stage+3],23,pop)
	txt(200,322,ITEMS[d.first]+"  +  ?" if d.first>=0 else "Pick two resources")
	for i in stage+3:
		btn(12+95*(i%4),351+56*floori(i/4.0),90,ITEMS[i],i,d.first==i)
	btn(14,583,372,"Try "+ITEMS[RECIPES[stage-1][0]] if d.clue else "Reveal one ingredient",99)
