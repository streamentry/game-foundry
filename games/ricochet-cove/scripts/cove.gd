extends Node2D

const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const TYPES = [preload("tidewheel.gd"),preload("quarry.gd"),preload("diver.gd")]
const NAMES = ["Tidewheel","Lantern Quarry","Pearl Diver"]
const SHORT = ["Tide","Quarry","Pearls"]
const INK = Color("071520")
const WHITE = Color("fff6de")
const DIM = Color("abc5cc")
const GOLD = Color("ffd274")
const CORAL = Color("ff927c")
const PANEL = Color("183240")
const ACCENTS = [Color("7afacf"),Color("ffd486"),Color("ffc6cf")]
const HELP = [
	"Tap Switch to enter the inner track.\nCross the striped gate on that track\nto launch. The outer track lets you\nwait for a better angle.\n\nLight all three ringed buoys within\nfive launches. Broken tiles stay gone.\nTap the board once in flight to aim.",
	"Tap a mirror to rotate it. A stud\nmarks a fixed mirror. Fire to light\nall three lamps in a single shot.\n\nDots show the previous path. Chalk\nsends the spark back once, then\ncrumbles. The source reflects it\nback. Hint rings a mirror to turn.",
	"Tap the reef to aim, then Dive.\nCollect shells and avoid red drains.\nReach the target within three runs.\n\nBank ends the run safely. Dive again\nto double new pearl values and add\na drain. A drain costs this run’s haul.\nSteer twice per dive. Gold pays triple."
]
var solo = -1
var time = 0.0
var records = [{},{},{}]
var save_path = "user://cove.dat"
var games = []
var mode = 0
var g
var accent
var h = 700.0
var mid = Vector2(195,340)
var zoom = 1.0
var offset = Vector2.ZERO
var sheet = ""
var selected_stage = 1
var sound = true
var best = [0,0,0]
var clock = 0.0
var autosave = 0.0
var buttons = []
var switch
var audio = AudioStreamPlayer.new()

var sparks = []
var larger = false

func _ready():
	for t in TYPES:
		games.append(t.new())
	add_child(audio)
	restore()
	for arg in OS.get_cmdline_user_args():
		if arg in SHORT:
			mode = SHORT.find(arg)
	solo = int(ProjectSettings.get_setting("application/cove/solo",-1))
	if solo in [0,1,2]:
		mode = solo
	select(mode)
	resize()
	get_viewport().size_changed.connect(resize)

func resize():
	var size = get_viewport_rect().size
	var area = Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		var safe = Rect2(DisplayServer.get_display_safe_area())
		var ratio = size/Vector2(DisplayServer.screen_get_size())
		if safe.has_area():
			area = Rect2(safe.position*ratio,safe.size*ratio)
	zoom = minf(area.size.x/390.0,area.size.y/684.0)
	h = minf(890,area.size.y/zoom)
	offset = area.get_center()-Vector2(195,h/2)*zoom
	mid = Vector2(195,0.5*h-9)
	if switch:
		switch.position = offset+Vector2(22,h/2+80)*zoom
		switch.scale = Vector2.ONE*zoom

func select(i):
	mode = i
	g = games[i]
	accent = ACCENTS[i]
	sparks.clear()
	sheet = ""
	if switch:
		switch.queue_free()
		switch = null

func snapshot():
	var all = []
	for game in games:
		var fields = {}
		for prop in game.get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.name!="rng":
				fields[prop.name] = game.get(prop.name)
		all.append(fields)
	return [2,mode,sound,larger,best,all,games[2].rng.state,records]

func save():
	var f = FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if f:
		var payload = var_to_bytes(snapshot())
		f.store_32(hash(payload))
		f.store_buffer(payload)
		f.close()
		DirAccess.rename_absolute(save_path+".tmp",save_path)

func restore():
	if not FileAccess.file_exists(save_path):
		return
	var f = FileAccess.open(save_path,FileAccess.READ)
	if not f or f.get_length()<12 or f.get_length()>200000:
		return
	var check = f.get_32()
	var payload = f.get_buffer(f.get_length()-4)
	if hash(payload)!=check:
		return
	var data = bytes_to_var(payload)
	if not data is Array or data.size()<7 or not data[0] in [1,2] or not data[1] in [0,1,2]:
		return
	if not data[4] is Array or data[4].size()!=3 or not data[5] is Array or data[5].size()!=3:
		return
	if data[0]==1:
		# The new board geometry cannot safely reuse an old mid-flight path.
		for i in 3:
			games[i] = TYPES[i].new(clampi(data[5][i].get("level",1),1,12))
		mode = data[1]
		best = data[4]
		sound = data[2]
		larger = data[3]
		return
	if data.size()!=8:
		return
	records = data[7]
	var defaults = snapshot()[5]
	for i in 3:
		if not data[5][i] is Dictionary:
			return
		for key in defaults[i]:
			if typeof(data[5][i].get(key))!=typeof(defaults[i][key]):
				return
	for i in 3:
		for key in defaults[i]:
			games[i].set(key,data[5][i][key])
	mode = data[1]
	sound = data[2]
	larger = data[3]
	best = data[4]
	games[2].rng.state = data[6]

func _notification(what):
	if g and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		save()
		if sheet=="" and g.result=="":
			sheet = "Paused"

func tone(freq):
	if not sound or DisplayServer.get_name()=="headless":
		return
	var s = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	var samples = PackedByteArray()
	samples.resize(4410)
	for i in 2205:
		samples.encode_s16(i*2,int(5500*sin(TAU*i*freq/22050.0)*pow(1.0-i/2205.0,3)))
	s.data = samples
	audio.stream = s
	audio.play()

func _process(dt):
	if sheet=="" and g.result=="":
		time += dt
		clock += minf(dt,0.15)
		while clock>=1.0/120:
			var before = g.hits
			var active = (mode==1 and g.flying) or (mode==2 and g.phase=="swim")
			g.tick(1.0/120)
			clock -= 1.0/120
			if active and ((mode==1 and not g.flying) or (mode==2 and g.phase!="swim")):
				save()
			if before!=g.hits:
				tone(400+g.hits%8*75)
				var spot = mid+g.ball if mode!=1 else cell(g.lit.back())
				for i in 6:
					sparks.append([spot,Vector2.from_angle(i*TAU/6)*80,0.28])
			if g.result!="":
				if won():
					record_win()
				tone(990 if won() else 190)
				save()
				break
		autosave += dt
		if autosave>3 and (mode==0 or (mode==1 and g.flying) or (mode==2 and g.phase=="swim")):
			autosave = 0
			save()
	for s in sparks:
		s[0]+=s[1]*dt
		s[2]-=dt
	while sparks.size()>0 and sparks[0][2]<=0:
		sparks.pop_front()
	queue_redraw()

func record_win():
	best[mode] = maxi(best[mode],g.level)
	var score = 0
	match mode:
		0: score = 5-g.shots
		1: score = g.tries
		2: score = g.bank
	var old = records[mode].get(g.level,score)
	records[mode][g.level] = maxi(old,score) if mode==2 else mini(old,score)

func won():
	return g.result in ["All buoys lit","Lanterns alight","Treasure secured"]

func _unhandled_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		tap((e.position-offset)/zoom)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			act("close" if sheet!="" else "Paused")
		elif e.keycode==KEY_SPACE and sheet=="":
			act("next" if g.result!="" else "play")

func tap(p):
	for b in buttons:
		if b[0].has_point(p):
			act(b[1])
			return
	if sheet!="" or g.result!="":
		return
	if mode==0 and g.flight>0 and p.distance_to(mid)<174:
		g.boost(p-mid)
		save()
	elif mode==0 and p.distance_to(mid)<174:
		act("play")
	elif mode==1:
		for i in g.mirrors.size():
			if cell(g.mirrors[i]).distance_to(p)<25:
				g.turn(i)
				tone(530)
				save()
				return
	elif mode==2 and g.phase=="swim" and abs(p.y-mid.y)<158:
		g.steer(p.x-mid.x)
		tone(235)
		save()
	elif mode==2 and g.phase!="swim" and abs(p.y-mid.y)<155:
		g.aim = clampi(roundi(atan2(p.x-mid.x,maxf(30,mid.y+140-p.y))/0.16),-4,4)
		tone(360)
		save()

func act(id):
	buttons.clear()
	tone(310)
	if id is String and id.begins_with("stage_"):
		selected_stage = int(id.trim_prefix("stage_"))
		sheet = "Change stage"
		return
	match id:
		"stages": sheet = "Stages"
		"change":
			games[mode] = TYPES[mode].new(selected_stage)
			if mode==0:
				games[mode].slow = g.slow
			select(mode)
		0,1,2: select(id)
		"close": select(mode)
		"Help","Paused","Restart": sheet = id
		"Options":
			sheet = id
			switch = Telemetry.switch_in(self)
			resize()
		"sound": sound = not sound
		"text": larger = not larger
		"slow": g.slow = not g.slow
		"bank": g.cash()
		"undo": g.undo()
		"hint": g.hint()
		"reset","next":
			var stage = g.level
			if id=="next" and won():
				stage = stage%12+1
			games[mode] = TYPES[mode].new(stage)
			if mode==0:
				games[mode].slow = g.slow
			select(mode)
		"play":
			match mode:
				0:
					if g.flight>0:
						g.boost(g.nearest())
					else:
						g.switch_lane()
				1: g.fire()
				2: g.dive()
	if won():
		record_win()
	save()

func box(r,c,radius=14):
	var style = StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(radius)
	draw_style_box(style,r)

func txt(x,y,s,sz=17,col=WHITE,width=360):
	var font = ThemeDB.fallback_font
	var fs = sz+(2 if larger else 0)
	while fs>16 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:
		fs-=1
	draw_string(font,Vector2(x-width/2.0,y+fs*0.35),s,HORIZONTAL_ALIGNMENT_CENTER,width,fs,col)

func ring(p,r,c,w=2):
	draw_arc(p,r,0,TAU,96,c,w,true)

func dot(p,r,c):
	draw_circle(p,r,c,true,-1,true)

func line(a,b,c,w=2):
	draw_line(a,b,c,w,true)

func btn(x,y,w,label,id,bright=false):
	var r = Rect2(x,y,w,50)
	buttons.append([r,id])
	var radius = [5,12,24][mode]
	var base = [PANEL,Color("693736"),Color("273367")][mode]
	box(r,accent if bright else base,radius)
	if bright:
		line(Vector2(x+radius,y+3),Vector2(x+w-radius,y+3),accent.lightened(0.45),2)
	txt(r.get_center().x,y+24,label,18,INK if bright else WHITE,w-8)

func _draw():
	if not g:
		return
	draw_set_transform(offset,0,Vector2.ONE*zoom)
	buttons.clear()
	scenery()
	if solo<0:
		for i in 3:
			btn(12+123*i,10,120,SHORT[i],i,i==mode)
	else:
		txt(195,34,["O R B I T    /    %02d","P A S S    /    %02d","R E E F    /    %02d"][mode]%g.level,16,accent)
	txt(195,94,NAMES[mode].to_upper() if mode==0 else NAMES[mode],29,WHITE,260)
	btn(12,70,48,"?","Help")
	btn(330,70,48,"Ⅱ","Paused")
	var stat
	var hint
	match mode:
		0:
			stat = "%d launches    /    %d of 3 lit" % [g.shots,3-g.marks.size()]
			hint = ("Tap to redirect" if g.pulse else "Pulse spent") if g.flight>0 else ("Switch inward to launch" if g.lane else "Switch outward to wait")
			tide()
			btn(15,h-122,116,"Slow ✓" if g.slow else "Slow","slow")
			if g.flight>0 and not g.pulse:
				txt(258,h-97,"Flight  ·  %.1f s"%maxf(0,g.flight),18,accent,220)
			else:
				btn(140,h-122,235,"Switch tracks" if g.flight<=0 else "Pulse to buoy","play",true)
		1:
			stat = "%d shots    /    %d of 3 lit" % [g.tries,g.lit.size()]
			hint = "Follow the spark" if g.flying else "Tap a mirror to turn it"
			quarry()
			if g.flying:
				txt(195,h-97,"Tracing the beam…",18,accent)
			else:
				btn(15,h-122,83,"Undo","undo")
				btn(106,h-122,83,"Hint","hint")
				btn(197,h-122,178,"Fire spark","play",true)
		2:
			stat = "Bank %d/%d   ·   Haul %d   ·   Run %d/3" % [g.bank,g.target,g.haul,g.run]
			hint = "Tap the reef to aim" if g.phase!="swim" else ("Tap to steer  ·  %d left"%g.fins if g.fins else "Riding the current")
			if g.notice!="":
				hint = g.notice+"  ·  Tap to aim"
			diver()
			if g.phase=="choice":
				btn(15,h-122,170,"Bank %d"%g.haul,"bank")
				btn(195,h-122,180,"Dive ×%d"%(1<<g.depth),"play",true)
			else:
				if g.phase=="swim":
					txt(195,h-97,"Dive %d   ·   ×%d pearls"%[g.depth+1,1<<g.depth],19,accent)
				else:
					btn(15,h-122,360,"Dive","play",true)
	txt(195,141,stat,18,accent)
	txt(195,h-147,hint,17,DIM)
	btn(129,h-61,132,"Stage %02d"%g.level,"stages")
	btn(15,h-61,108,"Options","Options")
	btn(267,h-61,108,"Restart","Restart")
	for s in sparks:
		dot(s[0],s[2]*10,GOLD)
	if sheet!="" or g.result!="":
		overlay()

func overlay():
	buttons.clear()
	box(Rect2(0,0,390,h),Color("071520e8"),0)
	var y = h/2
	box(Rect2(10,y-224,370,448),Color("102735"),24)
	txt(195,y-180,g.result if sheet=="" else sheet,27,accent)
	match sheet:
		"Stages":
			for i in 12:
				var stage = i+1
				var x = 36+81*(i%4)
				var top = y-104+71*floori(i/4.0)
				if stage<=best[mode]+1:
					btn(x,top,72,str(stage),"stage_"+str(stage),stage==g.level)
				else:
					txt(x+36,top+25,"–",19,DIM,70)
			txt(195,y+112,"Clear a stage to unlock the next.",17,DIM)
		"Change stage":
			txt(195,y-60,"Replace this round with stage %d?"%selected_stage,18)
			btn(30,y+64,330,"Start stage","change",true)
		"Help":
			var lines = HELP[mode].split("\n")
			for i in lines.size():
				txt(195,y-125+i*30,lines[i],17,WHITE,350)
		"Options":
			btn(30,y-125,330,"Sound "+("on" if sound else "off"),"sound")
			btn(30,y-64,330,"Large text "+("on" if larger else "off"),"text")
			txt(195,y+36,"Highest stage cleared  ·  %d"%best[mode],17,DIM)
		"Restart":
			txt(195,y-65,"Start this stage over?",20)
			btn(30,y+64,330,"Restart stage","reset",true)
		"Paused":
			txt(195,y-10,"Progress saved on this device",18)
		_:
			txt(195,y-64,"Stage %d   ·   %s"%[g.level,NAMES[mode]],20)
			var recap = ""
			match mode:
				0: recap = "%d buoys lit   ·   %d launches"%[3-g.marks.size(),5-g.shots]
				1: recap = "Solved in %d shot%s"%[g.tries,"" if g.tries==1 else "s"]
				2: recap = "%d banked   ·   %d shells"%[g.bank,g.hits]
			txt(195,y-12,recap,18,DIM)
			btn(30,y+65,330,("Play again" if g.level==12 else "Next stage") if won() else "Try again","next",true)
			if won():
				txt(195,y+28,["Fewest launches","Fewest shots","Best haul"][mode]+"  ·  "+str(records[mode].get(g.level,0)),17,accent)
			if solo>=0:
				btn(30,y+141,330,"Replay stage","reset")
			else:
				for i in 3:
					btn(21+i*117,y+141,112,SHORT[i],i if i!=mode else "reset")
			return
	btn(30,y+146,330,"Cancel" if sheet in ["Restart","Change stage"] else "Resume","close",sheet!="Restart")

func wake():
	for i in g.trail.size():
		dot(mid+g.trail[i],1+i*0.26,accent.darkened(0.8-0.035*i))
	dot(mid+g.ball,10,accent.darkened(0.4))
	dot(mid+g.ball,6,WHITE)

func tide():
	dot(mid,171,Color("0d2934"))
	ring(mid,173,Color("207f74"),1)
	for i in range(0,360,45):
		var v = Vector2.from_angle(deg_to_rad(i))
		line(mid+v*146,mid+v*170,Color("27605c"),2)
	for i in 60:
		var a = Vector2.from_angle(TAU*i/60)
		line(mid+a*163,mid+a*(170 if i%5==0 else 166),DIM if i%5==0 else PANEL)
	for i in 2:
		ring(mid,132+i*22,accent if g.lane==i else Color("385967"),2)
	ring(mid,118,Color("367177"),3)
	for i in range(-3,4):
		var v = Vector2.from_angle(g.gate+0.055*i)
		line(mid+v*115,mid+v*141,GOLD,4)
	for p in g.blocks:
		var tint = Color("156976").lerp(accent,(p.y+110)/270.0)
		box(Rect2(mid+p-Vector2(6,6),Vector2(12,12)),tint,3)
	for p in g.marks:
		dot(mid+p,16,INK)
		ring(mid+p,12,GOLD,3)
		dot(mid+p,5,WHITE)
	if g.ripple>0:
		ring(mid+g.blast,48*(1-g.ripple/0.32),WHITE,2)
	if g.flight>0:
		if g.pulse and not g.marks.is_empty():
			ring(mid+g.nearest(),18+sin(time*6),CORAL,2)
		wake()
	else:
		var v = Vector2.from_angle(g.angle)
		var p = mid+v*(132+22*g.lane)
		for i in 9:
			dot(mid+v.rotated(-0.047*i)*(132+22*g.lane),8-i*0.75,accent.darkened(0.08*i))
		dot(p,8,WHITE)
		ring(p,11,accent)

func cell(p):
	return mid+(Vector2(p)-Vector2(3,4))*37

func quarry():
	box(Rect2(mid-Vector2(157,174),Vector2(314,348)),Color("c99864"),16)
	box(Rect2(mid-Vector2(154,171),Vector2(308,342)),Color("311f29"),14)
	for x in 7:
		line(cell(Vector2i(x,0)),cell(Vector2i(x,8)),Color("583239"),1)
	for y in 9:
		line(cell(Vector2i(0,y)),cell(Vector2i(6,y)),Color("583239"),1)
	for x in 7:
		for y in 9:
			dot(cell(Vector2i(x,y)),2,Color("696158"))
	var last = mini(int(g.elapsed),g.path.size()-1)
	for i in range(last):
		var p = cell(g.path[i])
		var q = cell(g.path[i+1])
		if g.flying:
			line(p,q,GOLD,3)
		else:
			for j in 4:
				dot(p.lerp(q,j/4.0),2,CORAL)
	if not g.flying:
		var m = cell(g.mirrors[0])
		line(cell(g.start),m,WHITE,2)
		line(m,m+Vector2.DOWN*24*g.slopes[0],WHITE,3)
	for p in g.chalk:
		if not g.flying or last<g.path.find(p):
			box(Rect2(cell(p)-Vector2(14,7),Vector2(28,14)),WHITE,3)
	for i in g.mirrors.size():
		var p = cell(g.mirrors[i])
		var v = Vector2(12,12*g.slopes[i])
		if i==g.hint_index:
			ring(p,22+2*sin(time*5),GOLD,3)
		dot(p,18,Color("095362"))
		ring(p,18,Color("68dfde"))
		line(p-v,p+v,WHITE,4)
		if g.level==1 and i==1:
			dot(p,5,INK)
	for point in g.lights:
		var p = cell(point)
		var on = point in g.lit
		line(p+Vector2(0,11),p+Vector2(0,17),CORAL,2)
		if on:
			dot(p,22,Color("ffbc4233"))
		line(p+Vector2(-7,-13),p+Vector2(7,-13),GOLD,3)
		line(p+Vector2(-7,13),p+Vector2(7,13),GOLD,3)
		box(Rect2(p-Vector2(10,10),Vector2(20,20)),GOLD if on else Color("d74129"),6)
		dot(p,5,WHITE if on else GOLD)
	dot(cell(g.start),10,CORAL)
	if g.flying and last>=0:
		var p = cell(g.path[last])
		var q = cell(g.path[mini(last+1,g.path.size()-1)])
		dot(p.lerp(q,fmod(g.elapsed,1.0)),7,WHITE)

func diver():
	box(Rect2(mid-Vector2(160,162),Vector2(320,324)),Color("438499"),30)
	box(Rect2(mid-Vector2(158,160),Vector2(316,320)),Color("112d50"),28)
	if g.current:
		for k in range(-4,5):
			var v = mid+Vector2(k*28+sin(time*2)*5,-139)
			for direction in [-1,1]:
				line(v,v+Vector2(-g.current*6,5*direction),Color("64b6be"),2)
	for i in 14:
		for j in 12:
			var p = mid+Vector2(-133+j*24,-135+i*20+3*sin(j+i))
			line(p,p+Vector2(6,2),Color("334463"))
	for v in g.oysters:
		var p = mid+v
		var shell = GOLD if g.bonus and g.treasure==v else accent
		if shell==GOLD:
			ring(p,16+sin(time*3),GOLD,2)
		dot(p,13,Color("695798"))
		for i in range(-2,3):
			line(p+Vector2(0,9),p+Vector2(i*5,-10+i*i),shell,2)
		dot(p+Vector2(0,4),5,WHITE)
	for v in g.drains:
		var p = mid+v
		dot(p,16,INK)
		ring(p,15,CORAL,3)
		for i in [-1,1]:
			line(p-Vector2(6,i*6),p+Vector2(6,i*6),CORAL,3)
	if g.phase!="swim":
		var d = Vector2.UP.rotated(g.aim*0.16)
		for i in range(1,12):
			dot(mid+g.ball+d*i*12,2.5,GOLD)
	wake()

func scenery():
	var top = [Color("051721"),Color("351925"),Color("112949")][mode]
	var bottom = [Color("07131e"),Color("983d33"),Color("161536")][mode]
	for i in 64:
		var u = i/64.0
		draw_rect(Rect2(0,h*u,390,h/64.0+1),top.lerp(bottom,u))
	match mode:
		0:
			for i in 13:
				line(Vector2(3+i*32,156),Vector2(3+i*32,h-170),Color("0e2832"),1)
			for i in range(170,int(h)-162,32):
				line(Vector2(0,i),Vector2(390,i),Color("0e2832"),1)
			for side in [-1,1]:
				for j in 23:
					var x = 195+side*185
					line(Vector2(x,mid.y+(j-11)*12),Vector2(x-side*(9 if j%5==0 else 4),mid.y+(j-11)*12),Color("367175"),2)
		1:
			dot(Vector2(330,mid.y-94),54,Color("ee8950"))
			for i in range(0,390,3):
				var y = mid.y-20+45*sin(i*0.03)+18*cos(i*0.08)
				line(Vector2(i,y),Vector2(i,mid.y+145),Color("773b3b"),4)
				var ridge = mid.y+78+48*cos(i*0.035)
				line(Vector2(i,ridge),Vector2(i,mid.y+150),Color("472733"),4)
			for i in 28:
				var y = fmod(i*67+time*14,316)-158
				var p = Vector2(17+sin(i+time)*9+356*(i%2),mid.y+y)
				line(p,p+Vector2(4,3),Color("ffab80"),3)
		2:
			for i in 33:
				var y = fmod(i*49+time*(9+i%7),330)
				ring(Vector2(15+sin(i+time)*7+360*(i%2),mid.y+165-y),2+i%5,Color("42859c"),1)
			for side in [-1,1]:
				for i in 6:
					var root = mid+Vector2(side*(165+i*4),160)
					var tip = root+Vector2(6*sin(i+time),-22-(i*47)%68)
					var tint = Color("46738e") if i%2 else Color("ad637e")
					line(root,tip,tint,4)
					for j in 4:
						var p = root.lerp(tip,j/5.0)
						line(p,p+Vector2(7 if j%2 else -7,-9),tint,3)
