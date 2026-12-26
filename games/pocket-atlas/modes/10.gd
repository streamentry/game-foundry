extends "res://scripts/play.gd"
const NOTES=["A bell floats in from the fog.","A family signals from the shoal.","The oldest net comes apart.","Storm glass clouds over.","A gull brings a ribbon of red.","A boat knocks at the rocks.","A stranger asks for shelter.","A chart washes up at noon.","A child counts the distant sails.","The last spare wick runs low.","A green light crosses the bay.","The fleet heads home."]
func config():
	base=Color("142039")
	pop=GOLD
	steps=["Guide the fleet home through the fog.","Every night costs one oil and one meal.","Gather stores or repair the beacon.","Make three repairs before dawn.","Survive every night with supplies.","The tide changes what each job yields."]
func fresh():
	d={"oil":4,"food":4,"repairs":0,"day":0,"nights":6+stage/4,"story":"You arrive at the old stone tower."}
func move(id):
	var gain=3+int((d.day+stage)%3==id)
	match id:
		0:d.oil+=gain
		1:d.food+=gain
		2:d.repairs+=1
	d.oil-=1
	d.food-=1
	d.day+=1
	d.story=NOTES[(stage+d.day-2)%12]
	if d.day==3 and stage>=4:
		d.story=["A spare barrel washes ashore.","The nets bring in a second catch.","The keeper patches a second lens."][id]
		if id==0:d.oil+=1
		elif id==1:d.food+=1
		else:d.repairs+=1
	if d.oil<0 or d.food<0:finish(false,"The lamp ran dry" if d.oil<0 else "The stores ran out")
	elif d.day==d.nights:finish(d.repairs>=3,"The fleet is safe" if d.repairs>=3 else "The beacon needs three repairs")
func show_board():
	stars()
	txt(200,126,"Night %d of %d"%[d.day+1,d.nights])
	dot(Vector2(87,203),34,IVORY)
	dot(Vector2(100,193),33,base)
	var a=Vector2(226,239)
	poly([a,a+Vector2(-225,-60+24*sin(t)),a+Vector2(-225,10+24*sin(t))],Color(1,0.86,0.46,0.12+0.09*d.repairs))
	poly([a+Vector2(-17,12),a+Vector2(17,12),a+Vector2(32,124),a+Vector2(-32,124)],IVORY)
	rect(203,225,46,29,GOLD,3)
	poly([Vector2(195,225),Vector2(226,198),Vector2(257,225)],RED)
	for i in 3:rect(220,268+i*27,11,16,GOLD if d.repairs>i else base,2)
	poly([Vector2(25,394),Vector2(209,346),Vector2(330,357),Vector2(400,394)],Color("3f5368"))
	for i in 11:
		var p=Vector2(i*37,392+sin(i+t)*3)
		line(p,p+Vector2(29,2),SKY)
	txt(200,430,d.story,18)
	txt(200,483,"Oil  %d     Meals  %d     Repairs  %d / 3"%[d.oil,d.food,d.repairs],18,pop)
	txt(200,526,"Each night uses one oil and one meal",16)
	for i in 3:
		var b=3+int((d.day+stage)%3==i)
		btn(12+i*127,568,121,["Oil +%d"%b,"Fish +%d"%b,"Repair"][i],i,i==2 and d.repairs<3)
