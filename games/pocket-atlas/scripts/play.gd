extends Node2D

const Telemetry=preload("res://scripts/telemetry/telemetry.gd")
const NIGHT=Color("0d1929")
const IVORY=Color("fff5de")
const RED=Color("ff9479")
const MINT=Color("86ebcc")
const GOLD=Color("ffce71")
const SKY=Color("87caff")
const LILAC=Color("dcb2ff")
const C=Vector2(200,350)
var title=""
var slug=""
var base=NIGHT
var ink=IVORY
var pop=GOLD
var panel=Color("22364b")
var steps=[]
var total=12
var stage=1
var d={}
var wins={}
var sheet=""
var outcome=""
var note=""
var ttl=0.0
var t=0.0
var dt_pool=0.0
var elapsed=0.0
var flash=0.0
var hit=[]
var hold=false
var pointer=Vector2.ZERO
var origin=Vector2.ZERO
var unit=1.0
var rng=RandomNumberGenerator.new()
var silent=false
var large=false
var audio=AudioStreamPlayer.new()
var sounds={}
var privacy
var file=""

func config(): pass
func fresh(): pass
func show_board(): pass
func tick(_dt): pass
func move(_id): pass
func down(_p): pass
func drag(_p): pass
func up(_p): pass
func resume_game(): pass
func next_round(): reset(stage%total+1)

func _ready():
	file="user://"+slug+".dat"
	add_child(audio)
	config()
	panel=base.lerp(ink,0.115)
	resize()
	get_viewport().size_changed.connect(resize)
	reset(1)
	load_progress()

static func read_progress(path,game_id,limit):
	var f=FileAccess.open(path,FileAccess.READ)
	if f and f.get_length()>8 and f.get_length()<1000000:
		var checksum=f.get_32()
		var data=f.get_buffer(f.get_length()-4)
		if hash(data)==checksum:
			var v=bytes_to_var(data)
			if v is Array and v.size()==10 and v[0]==game_id and v[1] in range(1,limit+1) and v[3] is Dictionary:
				return v
	return []

func load_progress():
	var v=read_progress(file,slug,total)
	if not v.is_empty():
		stage=v[1]
		d=v[2]
		wins=v[3]
		silent=v[4]
		large=v[5]
		rng.state=v[6]
		outcome=v[7]
		sheet=v[8]
		t=v[9]
		resume_game()

func resize():
	var area=Rect2(Vector2.ZERO,get_viewport_rect().size)
	if OS.has_feature("mobile"):
		var safe=Rect2(DisplayServer.get_display_safe_area())
		var ratio=area.size/Vector2(DisplayServer.screen_get_size())
		if safe.has_area(): area=Rect2(safe.position*ratio,safe.size*ratio)
	unit=minf(area.size.x/400,area.size.y/720)
	origin=area.get_center()-Vector2(200,360)*unit
	if privacy:
		privacy.scale=Vector2.ONE*unit
		privacy.position=origin+Vector2(24,445)*unit

func reset(n):
	stage=n
	rng.seed=777+stage*377
	sheet=""
	outcome=""
	ttl=0
	d={}
	t=0
	hold=false
	dt_pool=0
	fresh()

func save():
	var f=FileAccess.open(file+".tmp",FileAccess.WRITE)
	if f:
		var bytes=var_to_bytes([slug,stage,d,wins,silent,large,rng.state,outcome,sheet if sheet in ["Win","Loss"] else "Pause",t])
		f.store_32(hash(bytes))
		f.store_buffer(bytes)
		f.close()
		DirAccess.rename_absolute(file+".tmp",file)

func finish(ok,detail):
	if sheet!="": return
	sheet="Win" if ok else "Loss"
	outcome=detail
	hold=false
	flash=1.0 if ok else 0.0
	if ok: wins[stage]=true
	chime(880 if ok else 180)
	save()

func message(s):
	ttl=1.5
	note=s

func chime(hz=440):
	if silent or DisplayServer.get_name()=="headless": return
	if not sounds.has(hz):
		var s=AudioStreamWAV.new()
		s.format=AudioStreamWAV.FORMAT_16_BITS
		s.mix_rate=22050
		var buf=PackedByteArray()
		buf.resize(4410)
		for i in 2205:
			buf.encode_s16(i*2,int(4500*sin(TAU*i*hz/22050.0)*pow(1-i/2205.0,3)))
		s.data=buf
		sounds[hz]=s
	audio.stream=sounds[hz]
	audio.play()

func _notification(what):
	if is_node_ready() and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_CLOSE_REQUEST]:
		if sheet=="": sheet="Pause"
		hold=false
		save()

func _process(dt):
	flash=maxf(flash-dt,0)
	if sheet=="":
		ttl-=dt
		dt_pool+=minf(dt,0.15)
		while dt_pool>=1.0/60 and sheet=="":
			t+=1.0/60
			tick(1.0/60)
			dt_pool-=1.0/60
		elapsed+=dt
		if elapsed>=4:
			save()
			elapsed=0
	queue_redraw()

func _unhandled_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		var p=(e.position-origin)/unit
		if e.pressed: press(p)
		elif hold:
			hold=false
			if sheet=="": up(p)
	elif e is InputEventMouseMotion and hold and sheet=="":
		pointer=(e.position-origin)/unit
		drag(pointer)
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE and sheet not in ["Win","Loss"]:
		command("Pause" if sheet=="" else "close")

func press(p):
	hold=false
	for entry in hit:
		if entry[0].has_point(p):
			command(entry[1])
			return
	if sheet=="" and p.y>100 and p.y<642:
		hold=true
		pointer=p
		down(p)

func command(id):
	chime(380)
	if privacy:
		privacy.queue_free()
		privacy=null
	match id:
		"Pause","Help","Restart","Stages": sheet=id
		"close": sheet=""
		"again": reset(stage)
		"next": next_round()
		"sound": silent=not silent
		"size": large=not large
		"home":
			save()
			get_parent().catalog()
			return
		_:
			if id is String and id.begins_with("stage-"): reset(int(id.substr(6)))
			elif sheet=="": move(id)
	if sheet=="Pause":
		privacy=Telemetry.switch_in(self)
		resize()
	save()
	queue_redraw()

func rect(x,y,w,h,col,r=12):
	var style=StyleBoxFlat.new()
	style.bg_color=col
	style.set_corner_radius_all(r)
	draw_style_box(style,Rect2(x,y,w,h))

func dot(p,r,col):
	draw_circle(p,maxf(0.1,r),col,true,-1,true)

func ring(p,r,col,w=2):
	draw_arc(p,r,0,TAU,64,col,w,true)

func line(a,b,col,w=2):
	draw_line(a,b,col,w,true)

func poly(v,col):
	draw_colored_polygon(PackedVector2Array(v),col)

func txt(x,y,strval,sz=18,col=null,w=366):
	var s=str(strval)
	var font=ThemeDB.fallback_font
	var fs=sz+(2 if large else 0)
	while fs>16 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w: fs-=1
	draw_string(font,Vector2(x-w*0.5,y+fs*0.35),s,HORIZONTAL_ALIGNMENT_CENTER,w,fs,ink if col==null else col)

func btn(x,y,w,s,id,hot=false,height=50):
	hit.append([Rect2(x,y,w,height),id])
	rect(x,y,w,height,pop if hot else panel,12)
	txt(x+w/2.0,y+height/2.0,s,18,base if hot else ink,w-6)

func bar(x,y,w,v,col):
	rect(x,y,w,8,panel,4)
	rect(x,y,maxf(2,clampf(v,0,1)*w),8,col,4)

func stars(seedval=0):
	for i in 40:
		dot(Vector2(12+(i*131+seedval)%376,130+(i*97)%339),1+sin(i+t)*0.5,ink.lerp(base,0.6))

func _draw():
	draw_set_transform(origin,0,Vector2.ONE*unit)
	hit.clear()
	rect(0,0,400,720,base,0)
	txt(200,41,title,25,ink,266)
	btn(12,16,51,"?","Help")
	btn(337,16,51,"Ⅱ","Pause")
	txt(200,89,"STAGE  %02d   /   %02d"%[stage,total],16,pop)
	show_board()
	if ttl>0 and sheet=="":
		rect(16,104,368,47,pop)
		txt(200,127,note,17,base)
	btn(14,650,111,"Restart","Restart")
	btn(133,650,134,"Stages","Stages")
	btn(275,650,111,"Muted" if silent else "Sound","sound")
	if sheet!="": overlay()
	if sheet=="Win" and flash>0:
		for i in 30:
			var p=Vector2(200,157)+Vector2.from_angle(TAU*i/30.0)*(42+(1-flash)*(90+25*(i%3)))
			dot(p,flash*4,[MINT,GOLD,RED,LILAC][i%4])

func overlay():
	hit.clear()
	rect(0,0,400,720,Color("070e1bd9"),0)
	rect(10,91,380,538,base,22)
	var headline={"Win":"Stage clear","Loss":"Try again","Help":"How to play"}.get(sheet,sheet)
	txt(200,145,headline,29,pop)
	match sheet:
		"Win","Loss":
			txt(200,233,outcome,21)
			txt(200,295,"%d of %d stages cleared"%[wins.size(),total])
			if sheet=="Win":
				btn(35,363,330,"Next stage" if stage<total else "Play from start","next",true)
			btn(35,433,330,"Replay stage","again",sheet=="Loss")
			btn(35,534,330,"Stage list","Stages")
			return
		"Help":
			for j in steps.size(): txt(200,218+j*39,steps[j],18,ink,350)
		"Stages":
			for i in total:
				var x=41+81*(i%4)
				var y=200+65*floori(i/4.0)
				if i==0 or wins.has(i) or stage==i+1:
					btn(x,y,74,str(i+1),"stage-"+str(i+1),wins.has(i+1))
				else: txt(x+37,y+25,"–",18,ink,70)
		"Restart":
			txt(200,260,"Restart this stage?")
			btn(35,378,330,"Restart","again",true)
		"Pause":
			btn(35,220,330,"Large text   "+("on" if large else "off"),"size")
			btn(35,282,330,"Sound   "+("off" if silent else "on"),"sound")
			if get_parent().solo<0: btn(35,344,330,"All games","home")
	if outcome!="":
		btn(35,530,330,"Replay","again",true)
	else:
		btn(35,530,330,"Resume","close",true)
