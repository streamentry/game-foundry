extends Node2D

const GAMES = ["Island Duel","Tiny Civilization","Merge Orbit","Paper Flight","Hidden Family","Draw the Journey","The Last Lighthouse","Word Detective","Clockwork Village","Word Trails","Garden Guardians","Where on Earth","Think Twice","Gravity Tunnel","Perfect Timing","Rooftop Dusk","Wobbly Olympics"]
var current
var solo = -1

func _ready():
	solo = int(ProjectSettings.get_setting("application/atlas/entry",-1))
	if solo>=0:
		open(solo)
	else:
		catalog()

const Play=preload("res://scripts/play.gd")
const ACTIONS=["Aim across the bay","Combine resources","Rotate and fuse","Fold and fly","Find the connection","Draw a rail","Guide the fleet","Crack a word","Build a workshop","Trace a theme","Defend the orchard","Pin a city","Spot the trick","Dodge the gates","Hold and release","Jump the skyline","Balance each step"]
var heading
var offset=0

func label_for(parent,caption,at,size,color):
	var label=Label.new()
	label.text=caption
	label.position=at
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	parent.add_child(label)
	return label

func layout():
	if not is_instance_valid(heading): return
	var area=get_viewport_rect()
	if OS.has_feature("mobile"):
		var safe=Rect2(DisplayServer.get_display_safe_area())
		var scale_factor=area.size/Vector2(DisplayServer.screen_get_size())
		if safe.has_area(): area=Rect2(safe.position*scale_factor,safe.size*scale_factor)
	var width=minf(520,area.size.x-32)
	heading.position=Vector2(area.get_center().x-width/2,area.position.y+12)
	current.position=heading.position+Vector2(0,90)
	current.size=Vector2(width,area.size.y-116)

func catalog():
	if current: current.queue_free()
	heading=Control.new()
	add_child(heading)
	var scroll=ScrollContainer.new()
	current=scroll
	add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var col=VBoxContainer.new()
	col.add_theme_constant_override("separation",9)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var cleared=0
	for i in GAMES.size():
		var id=GAMES[i].to_lower().replace(" ","-")
		var data=Play.read_progress("user://"+id+".dat",id,12)
		var count=0 if data.is_empty() else data[3].size()
		cleared+=count
		var button=Button.new()
		col.add_child(button)
		button.tooltip_text=GAMES[i]
		button.accessibility_name=GAMES[i]
		button.custom_minimum_size.y=88
		for state in ["normal","hover","pressed"]:
			var style=StyleBoxFlat.new()
			style.bg_color=Color({"normal":"14263a","hover":"203953","pressed":"30516a"}[state])
			style.set_corner_radius_all(16)
			button.add_theme_stylebox_override(state,style)
		var art=TextureRect.new()
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.texture=load("res://icons/%02d.svg"%(i+4))
		art.position=Vector2(12,12)
		art.size=Vector2(64,64)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		button.add_child(art)
		label_for(button,GAMES[i],Vector2(90,9),19,"fff5de")
		label_for(button,ACTIONS[i],Vector2(90,35),14,"bdd1de")
		for j in 12:
			var bar=ColorRect.new()
			bar.position=Vector2(90+j*15,66)
			bar.size=Vector2(12,4)
			bar.color=Color("80e3bd") if not data.is_empty() and data[3].has(j+1) else Color("344c63")
			bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
			button.add_child(bar)
		button.pressed.connect(open.bind(i))
	label_for(heading,"Pocket Atlas",Vector2(0,0),32,"fff5de")
	label_for(heading,"17 games    /    %d of 204 stages cleared"%cleared,Vector2(1,50),16,"86ebcc")
	if not get_viewport().size_changed.is_connected(layout):
		get_viewport().size_changed.connect(layout)
	layout()
	scroll.set_deferred("scroll_vertical",offset)

func open(i):
	if heading:
		offset=current.scroll_vertical
		heading.queue_free()
		heading=null
	if current: current.queue_free()
	current=load("res://modes/%02d.gd"%(i+4)).new()
	current.title=GAMES[i]
	current.slug=GAMES[i].to_lower().replace(" ","-")
	add_child(current)
