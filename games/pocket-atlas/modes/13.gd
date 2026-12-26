extends "res://scripts/play.gd"
const MAPS=[["At sea","BOAT","SAIL","WAVE","FISH"],["Kitchen","FORK","BOWL","SALT","OVEN"],["Forest","PINE","LEAF","MOSS","FERN"],["Night sky","MOON","STAR","DUSK","DARK"],["Weather","WIND","SNOW","HAIL","RAIN"],["Farm","BARN","GOAT","CORN","SEED"],["Travel","ROAD","TRIP","RAIL","TAXI"],["Workshop","TOOL","NAIL","WOOD","VICE"],["Reading","BOOK","PAGE","WORD","TALE"],["Mountain","PEAK","HIKE","ROCK","CAVE"],["Music","BASS","HORN","BEAT","DRUM"],["Seaside","SAND","TIDE","REEF","CRAB"]]
const ROUTE=[0,4,5,1,2,3,7,6,10,11,15,14,13,9,8,12]
func config():
	base=Color("ebf2d9")
	ink=Color("154733")
	pop=Color("19674d")
	steps=["Trace four words about one theme.","Tap or drag through neighboring tiles.","Every answer uses four letters.","A trail can bend around a corner.","Tap the tail to step back.","Hint spells the next unsolved word."]
func fresh():
	d={"letters":[],"selected":[],"found":[],"paths":[],"order":[]}
	d.letters.resize(16)
	for i in 16:
		var p=ROUTE[i]
		for j in stage%4:p=(p%4)*4+3-p/4
		if stage%3==0:p=(p/4)*4+3-p%4
		d.order.append(p)
		d.letters[p]=MAPS[stage-1][1+i/4][i%4]
func pos(i):
	return Vector2(75+(i%4)*83,218+(i/4)*83)
func down(p): select_letter(p,false)
func drag(p):select_letter(p,true)
func select_letter(p,motion):
	for i in 16:
		if pos(i).distance_to(p)>34:continue
		if i in d.selected:
			if not motion and d.selected.back()==i:d.selected.pop_back()
			return
		if d.selected.size() and pos(i).distance_to(pos(d.selected.back()))>85:return
		d.selected.append(i)
		if d.selected.size()==4:
			var w=""
			for k in d.selected:w+=d.letters[k]
			if w in MAPS[stage-1].slice(1) and w not in d.found:
				d.paths.append(d.selected)
				d.found.append(w)
				chime(690)
			else:message("Try another trail")
			d.selected=[]
			if d.found.size()==4:finish(true,"All four trails found")
		return
func move(id):
	d.selected=[]
	if id==1:
		for w in MAPS[stage-1].slice(1):
			if w not in d.found:
				message("Look for "+w)
				return
func show_board():
	txt(200,133,MAPS[stage-1][0],24)
	for i in 16:dot(pos(i),35,panel)
	var paths=d.paths+[d.selected]
	for j in paths.size():
		var path=paths[j]
		for k in range(1,path.size()):
			line(pos(path[k-1]),pos(path[k]),[MINT,GOLD,SKY,LILAC,RED][j],19)
	for i in 16:
		var p=pos(i)
		if i in d.selected:dot(p,30,pop)
		txt(p.x,p.y,d.letters[i],27,base if i in d.selected else ink)
	txt(200,536,"   ".join(d.found) if d.found.size() else "Trace four hidden words",17)
	btn(16,575,176,"Clear",0)
	btn(204,575,180,"Hint",1,true)
