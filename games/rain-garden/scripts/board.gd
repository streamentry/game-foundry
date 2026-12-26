extends Node2D
# Pocket board shell v1.0. Vendored independently for each mobile project.
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const COUNT = 24
const INK = Color("152334")
const PAPER = Color("fffaea")
var title = ""
var guide = []
var end_word = ""
var base = INK
var front = PAPER
var accent = Color("ffbd50")
var primary = INK
var secondary = Color("2e4355")
var curve = 12
var mid = Vector2(195,345)
var h = 700.0
var zoom = 1.0
var offset = Vector2.ZERO
var level = 1
var best = {}
var logbook = []
var buttons = []
var panel = ""
var t = 0.0
var done = false
var was_record = false
var celebration = 0.0
var muted = false
var large = false
var calm = false
var hints = 0
var message = ""
var countdown = 0.0
var audio = AudioStreamPlayer.new()
var toggle
var file = "user://progress.v1"
var dragging = false
var anchor = Vector2.ZERO
var audio_cache = {}

func _ready():
	add_child(audio)
	style()
	layout()
	get_viewport().size_changed.connect(layout)
	load_progress()

func style(): pass
func setup(): pass
func board(): pass
func apply_move(_a): return false
func solved(): return false
func suggestion(): return null
func touch(_p,_motion): pass
func gesture(_v): pass
func key(_k): pass
func score(): return logbook.size()
func medal(): return "Moves"
func cleared(): pass
func released(): pass

func layout():
	var size = get_viewport_rect().size
	var region = Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		var safe = Rect2(DisplayServer.get_display_safe_area())
		if safe.has_area():
			var ratio = size/Vector2(DisplayServer.screen_get_size())
			region = Rect2(safe.position*ratio,safe.size*ratio)
	zoom = minf(region.size.x/390,region.size.y/700)
	h = minf(850,region.size.y/zoom)
	offset = region.get_center()-Vector2(195,h/2)*zoom
	mid = Vector2(195,h/2-6)
	if toggle:
		toggle.scale = Vector2.ONE*zoom
		toggle.position = offset+Vector2(18,h/2+78)*zoom

func load_progress():
	var data = []
	if FileAccess.file_exists(file):
		var f = FileAccess.open(file,FileAccess.READ)
		if f and f.get_length()>8 and f.get_length()<300000:
			var checksum = f.get_32()
			var bytes = f.get_buffer(f.get_length()-4)
			if hash(bytes)==checksum:
				var raw = bytes_to_var(bytes)
				if raw is Array and raw.size()==8 and raw[0]==title:
					data = raw
	if data.is_empty():
		begin(1)
		return
	best = data[2]
	muted = data[4]
	large = data[5]
	calm = data[6]
	begin(data[1],data[3])
	hints = data[7]
	if solved():
		done = true
		panel = "complete"

func save():
	var tmp = file+".tmp"
	var f = FileAccess.open(tmp,FileAccess.WRITE)
	if f:
		var bytes = var_to_bytes([title,level,best,logbook,muted,large,calm,hints])
		f.store_32(hash(bytes))
		f.store_buffer(bytes)
		f.close()
		DirAccess.rename_absolute(tmp,file)

func begin(n,actions=[]):
	level = clampi(n,1,COUNT)
	panel = ""
	done = false
	was_record = false
	celebration = 0
	dragging = false
	countdown = 0
	hints = 0
	logbook = []
	setup()
	for a in actions:
		if apply_move(a):
			logbook.append(a)
	cleared()

func undo():
	if logbook.is_empty():
		say("No moves yet")
		return
	var used = hints
	logbook.pop_back()
	begin(level,logbook.duplicate())
	hints = used
	save()

func play(a):
	if done or panel!="" or a==null:
		return
	if not apply_move(a):
		beep(160)
		return
	logbook.append(a)
	countdown = 0
	beep(330+logbook.size()%5*62)
	if solved():
		done = true
		was_record = not best.has(level) or score()<best[level]
		best[level] = mini(score(),best.get(level,score()))
		celebration = 0.85
		beep(880)
	save()

func say(s):
	message = s
	countdown = 1.65

func beep(hz):
	if muted or DisplayServer.get_name()=="headless":
		return
	if audio_cache.has(hz):
		audio.stream=audio_cache[hz]
		audio.play()
		return
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var bytes = PackedByteArray()
	bytes.resize(5292)
	for i in 2646:
		var phase = TAU*hz*i/22050.0
		if title=="Rain Garden": phase*=1+0.23*exp(-i/550.0)
		elif title=="Stone Passage": phase*=0.36
		bytes.encode_s16(i*2,int(4400*(sin(phase)+0.24*sin(phase*2.02))*pow(1-i/2646.0,3)))
	stream.data = bytes
	audio_cache[hz]=stream
	audio.stream = stream
	audio.play()

func _process(dt):
	if panel=="":
		if not calm:
			t += dt
		countdown -= dt
		if done:
			celebration -= dt
			if celebration<=0:
				panel = "complete"
	queue_redraw()

func _notification(what):
	if is_node_ready() and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		dragging = false
		save()
		if panel=="" and not done:
			panel = "Paused"

func _unhandled_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		var p = (e.position-offset)/zoom
		if e.pressed:
			press(p)
		elif dragging:
			dragging = false
			if panel=="" and not done:
				if p.distance_to(anchor)>25:
					gesture(p-anchor)
				released()
	elif e is InputEventMouseMotion and dragging and panel=="" and not done:
		touch((e.position-offset)/zoom,true)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE and not done:
			action("Paused" if panel=="" else "close")
		elif panel=="" and not done:
			if e.keycode==KEY_Z: undo()
			elif e.keycode==KEY_H: action("hint")
			else: key(e.keycode)

func press(p):
	dragging = false
	for b in buttons:
		if b[0].has_point(p):
			action(b[1])
			return
	if panel=="" and not done:
		anchor = p
		dragging = true
		touch(p,false)

func action(id):
	buttons.clear()
	if toggle:
		toggle.queue_free()
		toggle = null
	if id is int:
		begin(id)
	else:
		match id:
			"undo": undo()
			"hint":
				var a = suggestion()
				if a==null:
					say("Undo to find another path")
				elif (a is String and a=="back"):
					undo()
					hints+=1
					say("Back one step")
				else:
					hints+=1
					play(a)
			"next": begin(level%COUNT+1)
			"reset": begin(level)
			"close": panel = ""
			"Options":
				panel = id
				toggle = Telemetry.switch_in(self)
				layout()
			"music","type","motion":
				if id=="music": muted = not muted
				if id=="type": large = not large
				if id=="motion": calm = not calm
				panel = "Options"
				toggle = Telemetry.switch_in(self)
				layout()
			_: panel = id
	save()

func box(r,c,radius=12):
	var style = StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(radius)
	draw_style_box(style,r)

func dot(p,r,c):
	draw_circle(p,r,c,true,-1,true)

func ring(p,r,c,w=2):
	draw_arc(p,r,0,TAU,64,c,w,true)

func line(a,b,c,w=2):
	draw_line(a,b,c,w,true)

func shape(points,c):
	draw_colored_polygon(PackedVector2Array(points),c)

func txt(x,y,s,sz=17,col=null,width=360):
	var font = ThemeDB.fallback_font
	var fs = sz+(2 if large else 0)
	while fs>16 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:
		fs-=1
	draw_string(font,Vector2(x-width/2.0,y+fs*0.35),s,HORIZONTAL_ALIGNMENT_CENTER,width,fs,front if col==null else col)

func btn(x,y,w,label,id,hot=false):
	var r = Rect2(x,y,w,48)
	buttons.append([r,id])
	box(r,accent if hot else secondary,curve)
	txt(x+w/2.0,y+23,label,17,primary if hot else front,w-4)

func _draw():
	draw_set_transform(offset,0,Vector2.ONE*zoom)
	box(Rect2(0,0,390,h),base,0)
	buttons.clear()
	board()
	btn(14,15,48,"?","Help")
	btn(328,15,48,"Ⅱ","Paused")
	txt(195,38,title,26,front,258)
	btn(12,h-62,86,"Undo","undo")
	btn(104,h-62,86,"Hint","hint",true)
	btn(196,h-62,86,"Reset","Restart")
	btn(288,h-62,90,"Stages","Stages")
	if countdown>0 and not done:
		box(Rect2(24,mid.y-23,342,46),secondary,curve)
		txt(195,mid.y,message,17)
	if done and panel=="" and not calm:
		for i in 22:
			var v = Vector2.from_angle(TAU*i/22.0)
			dot(mid+v*(1-celebration)*(145+i%4*12),3+i%3,accent)
	if panel!="":
		menu()

func menu():
	buttons.clear()
	box(Rect2(0,0,390,h),Color("071425bd"),0)
	var y = h/2
	box(Rect2(10,y-239,370,478),base,22)
	txt(195,y-194,end_word if panel=="complete" else panel,25)
	match panel:
		"complete":
			txt(195,y-122,"Stage %02d / %02d"%[level,COUNT],18)
			txt(195,y-65,"%s  %d"%[medal(),score()],25)
			txt(195,y-12,"Best %d   ·   Hints %d"%[best[level],hints],17)
			var progress = "All 24 cleared" if best.size()==COUNT else "%d of %d cleared"%[best.size(),COUNT]
			txt(195,y+38,("New best  ·  " if was_record else "")+progress,17)
			btn(34,y+85,322,"Next stage" if level<COUNT else "Play from start","next",true)
			btn(34,y+155,322,"Replay","reset")
			return
		"Help":
			for i in guide.size():
				txt(195,y-130+31*i,guide[i],17,front,340)
		"Stages":
			for i in COUNT:
				var x = 28+(i%5)*68
				var top = y-149+58*floori(i/5.0)
				if i==0 or best.has(i) or i+1==level:
					btn(x,top,60,str(i+1),i+1,best.has(i+1))
				else:
					txt(x+30,top+23,"–",17,front,55)
		"Restart":
			txt(195,y-70,"Start this stage again?",20)
			btn(34,y+20,322,"Start over","reset",true)
		"Paused":
			txt(195,y-97,"Stage %02d   ·   %d cleared"%[level,best.size()],18)
			btn(32,y-15,326,"Options","Options")
			btn(32,y+48,326,"How to play","Help")
		"Options":
			btn(34,y-136,322,"Sound  "+("off" if muted else "on"),"music")
			btn(34,y-73,322,"Large text  "+("on" if large else "off"),"type")
			btn(34,y-10,322,"Reduce motion  "+("on" if calm else "off"),"motion")
	btn(32,y+166,326,"Resume","close",true)
