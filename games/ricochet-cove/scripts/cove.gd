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
const ACCENTS = [Color("60edcd"),GOLD,Color("bda6ff")]
const HELP = [
	"Tap Switch to enter the inner track.\nCross the striped gate on that track\nto launch. The outer track lets you\nwait for a better angle.\n\nLight all three ringed buoys within\nfive launches. Broken tiles stay gone.\nUse Slow for more time to react.",
	"Tap a mirror to rotate it. A stud\nmarks a fixed mirror. Fire to light\nall three lamps in a single shot.\n\nDots show the previous path. Chalk\nsends the spark back once, then\ncrumbles. The source reflects it\nback through the gap. Retry freely.",
	"Tap the reef to aim, then Dive.\nCollect shells and avoid red drains.\nBank 20 pearls within three runs.\n\nBank ends the run safely. Dive again\nto double new pearl values and add\na drain. A drain costs this run’s haul.\nFour safe dives bank automatically."
]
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
	return [1,mode,sound,larger,best,all,games[2].rng.state]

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
	if not data is Array or data.size()!=7 or data[0]!=1 or not data[1] in [0,1,2]:
		return
	if not data[4] is Array or data[4].size()!=3 or not data[5] is Array or data[5].size()!=3:
		return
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
					best[mode] = maxi(best[mode],g.level)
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
	if mode==0 and p.distance_to(mid)<174:
		act("play")
	elif mode==1:
		for i in g.mirrors.size():
			if cell(g.mirrors[i]).distance_to(p)<25:
				g.turn(i)
				tone(530)
				save()
				return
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
				0: g.switch_lane()
				1: g.fire()
				2: g.dive()
	if won():
		best[mode] = maxi(best[mode],g.level)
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
	box(r,accent if bright else PANEL,15)
	txt(r.get_center().x,y+24,label,18,INK if bright else WHITE,w-8)

func _draw():
	if not g:
		return
	draw_set_transform(offset,0,Vector2.ONE*zoom)
	buttons.clear()
	box(Rect2(0,0,390,h),INK,0)
	for i in 3:
		btn(12+123*i,10,120,SHORT[i],i,i==mode)
	txt(195,94,NAMES[mode],31,WHITE,270)
	btn(12,70,48,"?","Help")
	btn(330,70,48,"Ⅱ","Paused")
	var stat
	var hint
	match mode:
		0:
			stat = "%d launches    /    %d of 3 lit" % [g.shots,3-g.marks.size()]
			hint = "Clearing a path…" if g.flight>0 else ("Switch inward to launch" if g.lane else "Switch outward to wait")
			tide()
			btn(15,h-122,116,"Slow ✓" if g.slow else "Slow","slow")
			btn(140,h-122,235,"Switch tracks" if g.flight<=0 else "In flight","play",g.flight<=0)
		1:
			stat = "%d shots    /    %d of 3 lit" % [g.tries,g.lit.size()]
			hint = "Follow the spark" if g.flying else "Tap a mirror to turn it"
			quarry()
			btn(15,h-122,360,"Fire spark" if not g.flying else "In flight","play",not g.flying)
		2:
			stat = "Bank %d/20    /    Haul %d    /    Run %d/3" % [g.bank,g.haul,g.run]
			hint = "Tap the reef to aim" if g.phase!="swim" else "Collecting pearls…"
			if g.notice!="":
				hint = g.notice+"  ·  Tap to aim"
			diver()
			if g.phase=="choice":
				btn(15,h-122,170,"Bank %d"%g.haul,"bank")
				btn(195,h-122,180,"Dive ×%d"%(1<<g.depth),"play",true)
			else:
				btn(15,h-122,360,"Dive" if g.phase!="swim" else "Diving…","play",g.phase!="swim")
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
	if g.flight>0:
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
	box(Rect2(mid-Vector2(154,171),Vector2(308,342)),Color("232632"),23)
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
		dot(p,18,Color("095362"))
		ring(p,18,Color("68dfde"))
		line(p-v,p+v,WHITE,4)
		if g.level==1 and i==1:
			dot(p,5,INK)
	for point in g.lights:
		var p = cell(point)
		var on = point in g.lit
		if on:
			dot(p,22,Color("ffbc4233"))
		line(p+Vector2(-7,-13),p+Vector2(7,-13),GOLD,3)
		line(p+Vector2(-7,13),p+Vector2(7,13),GOLD,3)
		box(Rect2(p-Vector2(10,10),Vector2(20,20)),GOLD if on else Color("79432e"),6)
		dot(p,5,WHITE if on else GOLD)
	dot(cell(g.start),10,CORAL)
	if g.flying and last>=0:
		var p = cell(g.path[last])
		var q = cell(g.path[mini(last+1,g.path.size()-1)])
		dot(p.lerp(q,fmod(g.elapsed,1.0)),7,WHITE)

func diver():
	box(Rect2(mid-Vector2(158,160),Vector2(316,320)),Color("192640"),28)
	for i in 14:
		for j in 12:
			var p = mid+Vector2(-133+j*24,-135+i*20+3*sin(j+i))
			line(p,p+Vector2(6,2),Color("334463"))
	for v in g.oysters:
		var p = mid+v
		dot(p,13,Color("695798"))
		for i in range(-2,3):
			line(p+Vector2(0,9),p+Vector2(i*5,-10+i*i),accent,2)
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
