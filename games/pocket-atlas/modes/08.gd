extends "res://scripts/play.gd"
const GROUPS=[
["Fruit","Kiwi","Lime","Fig","Pear"],["Strings","Viola","Harp","Cello","Lute"],["Weather","Fog","Hail","Wind","Rain"],["Metals","Tin","Iron","Gold","Zinc"],
["Bakery","Roll","Loaf","Tart","Bun"],["Birds","Lark","Swan","Wren","Owl"],["At sea","Hull","Mast","Sail","Keel"],["Fabrics","Silk","Linen","Wool","Denim"],
["Trees","Oak","Elm","Pine","Maple"],["Chess","King","Rook","Pawn","Bishop"],["Footwear","Boot","Clog","Sandal","Heel"],["Gems","Ruby","Jade","Opal","Onyx"],
["Space","Moon","Sun","Comet","Star"],["Writing","Pen","Ink","Quill","Chalk"],["Rivers","Nile","Rhine","Volga","Seine"],["Insects","Fly","Bee","Ant","Moth"],
["At home","Chair","Bed","Desk","Sofa"],["Spices","Cumin","Clove","Mace","Chili"],["Sewing","Pin","Needle","Thread","Hem"],["Dances","Waltz","Salsa","Tango","Jive"],
["Flowers","Rose","Lily","Aster","Iris"],["Shapes","Oval","Cube","Cone","Ring"],["Fish","Tuna","Cod","Bass","Trout"],["Units","Volt","Watt","Ohm","Amp"],
["Station","Train","Rail","Track","Ticket"],["Camera","Lens","Flash","Film","Zoom"],["Bones","Rib","Femur","Skull","Spine"],["Colors","Blue","Red","Teal","Pink"],
["Water","Pond","Lake","Sea","Bay"],["Hats","Cap","Beret","Crown","Hood"],["Cooking","Fry","Bake","Boil","Steam"],["Fasteners","Bolt","Nut","Screw","Nail"]]
func config():
	base=Color("f8f0db")
	ink=Color("302f30")
	pop=Color("285c50")
	steps=["Select four tiles with a shared idea.","Check to reveal their family.","If three belong together, keep looking.","No time limit. A hint reveals one pair.","Finish all four families."]
func fresh():
	d={"order":[],"picked":[],"found":[],"attempts":0}
	for j in 4:
		var g=((stage-1)*3+j*7)%GROUPS.size()
		for k in 4:d.order.insert(rng.randi_range(0,d.order.size()),g*4+k)
func move(id):
	if id==99:
		d.picked=[]
		for n in d.order:
			if n/4 not in d.found and (not d.picked or n/4==d.picked[0]/4):
				d.picked.append(n)
				if d.picked.size()==2:break
	elif id==98:
		if d.picked.size()!=4:
			message("Select four first")
			return
		d.attempts+=1
		var counts={}
		var high=0
		for n in d.picked:
			var k=n/4
			counts[k]=counts.get(k,0)+1
			high=maxi(high,counts[k])
		if high==4:
			d.found.append(d.picked[0]/4)
			chime(710)
			if d.found.size()==4:finish(true,"Four families in %d checks"%d.attempts)
		else:message("One away" if high==3 else "Try another connection")
		d.picked=[]
	else:
		var n=d.order[id]
		if d.picked.has(n):d.picked.erase(n)
		elif d.picked.size()<4:d.picked.append(n)
func show_board():
	txt(200,133,"%d families found    ·    %d selected"%[d.found.size(),d.picked.size()])
	for i in 16:
		var n=d.order[i]
		var x=10+(i%4)*96
		var y=176+(i/4)*89
		var k=d.found.find(n/4)
		if k>=0:
			rect(x,y,91,82,[MINT,GOLD,LILAC,SKY][k])
			txt(x+45,y+41,GROUPS[n/4][0],16,ink,87)
		else:btn(x,y,91,GROUPS[n/4][1+n%4],i,n in d.picked,82)
	btn(12,563,132,"Show pair",99)
	btn(152,563,236,"Check group",98,true)
