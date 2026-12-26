extends "res://scripts/play.gd"
const CASES=[["SHELL","Found along a beach","A snail carries one"],["CLOCK","It has a face","It counts hours"],["BREAD","Made with patience","You can toast it"],["LEMON","Grows on a tree","A sour yellow fruit"],["BRUSH","It has a handle","It spreads paint"],["TRAIN","It follows a line","It runs on rails"],["GLASS","Made from sand","A window material"],["CLOUD","Drifts overhead","A source of rain"],["RIVER","Has two banks","Flows through a valley"],["FLAME","Needs air","Burns on a wick"],["HEART","A suit and a symbol","It pumps blood"],["LIGHT","Travels through a lens","A lamp produces it"]]
func config():
	base=Color("20242d")
	pop=GOLD
	steps=["Build a five-letter answer.","Green letters are in place.","Amber letters belong elsewhere.","A dark tile means no remaining match.","Use the clue to narrow the field.","You have five guesses."]
func fresh():
	d={"row":"","guesses":[],"clue":false,"keys":[]}
	for letter in CASES[stage-1][0]+"AOSTRIN":
		d.keys.insert(rng.randi_range(0,d.keys.size()),letter)
	d.used=[]
func grade(word):
	var a=CASES[stage-1][0]
	var result=[0,0,0,0,0]
	var counts={}
	for i in 5:
		if word[i]==a[i]:result[i]=2
		else:counts[a[i]]=counts.get(a[i],0)+1
	for i in 5:
		if result[i]==0 and counts.get(word[i],0)>0:
			counts[word[i]]-=1
			result[i]=1
	return result
func move(id):
	if id==12:
		if d.used.size():d.used.pop_back();d.row=d.row.left(-1)
	elif id==13:d.clue=true
	elif id==14:
		if d.row.length()!=5:
			message("Use five letters")
			return
		d.guesses.append(d.row)
		var correct=d.row==CASES[stage-1][0]
		if correct or d.guesses.size()==5:finish(correct,"The answer was "+CASES[stage-1][0])
		d.row=""
		d.used=[]
	elif id not in d.used and d.used.size()<5:
		d.used.append(id)
		d.row+=d.keys[id]
func show_board():
	txt(200,128,CASES[stage-1][2 if d.clue else 1],20,pop)
	for j in 5:
		var word=d.guesses[j] if j<d.guesses.size() else (d.row if j==d.guesses.size() else "")
		var grade_row=grade(word) if j<d.guesses.size() else []
		for i in 5:
			var p=Vector2(55+i*59,164+j*50)
			var c=panel if grade_row.is_empty() else [Color("555966"),Color("996110"),Color("12654f")][grade_row[i]]
			rect(p.x,p.y,54,45,c,7)
			if i<word.length():txt(p.x+27,p.y+22,word[i],23)
	for i in 12:
		btn(14+63*(i%6),432+(i/6)*59,57,"·" if i in d.used else d.keys[i],i)
	btn(14,565,100,"Back",12)
	btn(122,565,109,"Clue",13)
	btn(240,565,146,"Guess",14,true)
