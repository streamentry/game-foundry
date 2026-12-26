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

func catalog():
	if current: current.queue_free()
	var scroll = ScrollContainer.new()
	current = scroll
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	for i in GAMES.size():
		var button = Button.new()
		button.text = "%02d    %s"%[i+4,GAMES[i]]
		button.custom_minimum_size.y=68
		button.add_theme_font_size_override("font_size",22)
		button.pressed.connect(open.bind(i))
		col.add_child(button)

func open(i):
	if current: current.queue_free()
	current = load("res://modes/%02d.gd"%(i+4)).new()
	current.title=GAMES[i]
	current.slug=GAMES[i].to_lower().replace(" ","-")
	add_child(current)
