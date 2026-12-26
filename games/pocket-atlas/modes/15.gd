extends "res://scripts/play.gd"
const PLACES=[["Tokyo",35.68,139.69,"Mount Fuji lies to the west.","Japan"],["Paris",48.86,2.35,"The Seine passes an iron tower.","France"],["Cairo",30.04,31.24,"Look near the Nile Delta.","Egypt"],["Sydney",-33.87,151.21,"Sails of an opera house.","Australia"],["Rio",-22.91,-43.17,"A statue on Corcovado.","Brazil"],["New York",40.71,-74.01,"A torch above the harbor.","United States"],["Hanoi",21.03,105.85,"A red bridge on Hoan Kiem Lake.","Vietnam"],["Cape Town",-33.92,18.42,"A flat mountain at the Atlantic.","South Africa"],["Lima",-12.05,-77.04,"A desert capital on the Pacific.","Peru"],["London",51.51,-0.13,"A great clock on the Thames.","United Kingdom"],["Delhi",28.61,77.21,"A red fort by the Yamuna.","India"],["Reykjavik",64.15,-21.94,"A Nordic capital by a volcanic coast.","Iceland"]]
const LAND=[[-166,70,-73,72,-52,50,-83,21,-85,10,-113,26,-128,49],[-81,10,-47,5,-35,-7,-61,-55,-74,-43],[-17,34,18,38,51,10,23,-35,12,-34,2,3,-17,15],[-10,37,6,58,46,71,158,71,178,54,125,37,108,5,80,9,64,25,42,39],[112,-22,134,-11,154,-27,145,-40,115,-34]]
func config():
	title="Where on Earth?"
	base=Color("112741")
	pop=GOLD
	steps=["Identify a city from its local clues.","Tap the sketch map to drop a pin.","Use the country clue for help.","Submit within 900 km to advance.","A miss reveals distance and direction.","The map is schematic. Pins use latitude","and longitude for distance."]
func fresh():
	d={"pin":Vector2.ZERO,"clue":false,"tries":0,"report":"Tap the map to place a pin"}
func project(lon,lat):
	return Vector2(200+lon,349-lat*1.9)
func down(p):
	if p.x>=20 and p.x<=380 and p.y>=178 and p.y<=520:d.pin=p
func drag(p):down(p)
func move(id):
	if id==0:
		d.clue=true
		return
	if d.pin==Vector2.ZERO:return
	var row=PLACES[stage-1]
	var a=deg_to_rad((349-d.pin.y)/1.9)
	var b=deg_to_rad(row[1])
	var lon=wrapf(row[2]-(d.pin.x-200),-180,180)
	var km=roundi(6371*acos(clampf(sin(a)*sin(b)+cos(a)*cos(b)*cos(deg_to_rad(lon)),-1,1)))
	d.tries+=1
	if km<=900:finish(true,row[0]+"  ·  %d km away"%km)
	else:d.report="%d km · move %s %s"%[km,"north" if b>a else "south","east" if lon>0 else "west"]
func flag_clue():
	# Show three sampled colors, not a flag reconstruction.
	var palettes=["ffffff e83943 ffffff","16367d ffffff de313c","ef3043 ffffff 121212","123776 ffffff f3324b","3bb568 f7c93a 163d95","ce1630 ffffff 334175","e32b27 ffee59 e32b27","0d8057 f3c334 253585","d91a34 ffffff d91a34","113268 e5344c ffffff","fe922f ffffff 15854b","235897 ffffff e13442"]
	var colors=palettes[stage-1].split(" ")
	for i in 3:dot(Vector2(276+i*21,478),8,Color(colors[i]))
	txt(296,502,"Flag colors",16,IVORY,130)
func show_board():
	var row=PLACES[stage-1]
	txt(200,127,row[3],18)
	txt(200,158,row[4] if d.clue else "Find the city",17,pop)
	rect(20,178,360,342,Color("14466a"),7)
	for i in range(-150,180,30):line(project(i,-90),project(i,90),Color("35607b"),1)
	for i in range(-60,90,30):line(project(-180,i),project(180,i),Color("35607b"),1)
	for land in LAND:
		var v=[]
		for i in range(0,land.size(),2):v.append(project(land[i],land[i+1]))
		poly(v,Color("7ab598"))
	for city in PLACES:dot(project(city[2],city[1]),3,IVORY)
	flag_clue()
	if d.pin!=Vector2.ZERO:
		ring(d.pin,14,GOLD,3)
		dot(d.pin,4,GOLD)
	txt(200,550,d.report,17)
	btn(16,580,167,"Country clue",0)
	btn(193,580,191,"Check pin",1,true)
