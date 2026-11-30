extends SceneTree
## Board gestures never scroll the page. Real touch events go through the viewport:
## press, four drags, release. A drag that starts outside the board may scroll.
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Main=preload("res://scripts/main.gd")

const SWIPE_PX:float=140.0

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _touch(pos:Vector2,pressed:bool)->InputEventScreenTouch:
	var event:=InputEventScreenTouch.new()
	event.index=0
	event.pressed=pressed
	event.position=pos
	return event


func _drag(pos:Vector2,rel:Vector2)->InputEventScreenDrag:
	var event:=InputEventScreenDrag.new()
	event.index=0
	event.position=pos
	event.relative=rel
	return event


## Pushes one gesture from start by delta through the viewport transform.
func _gesture(start:Vector2,delta:Vector2)->void:
	var xf:Transform2D=root.get_final_transform()
	root.push_input(_touch(xf*start,true))
	await process_frame
	for k in range(1,5):
		var p:Vector2=start+delta*float(k)/4.0
		root.push_input(_drag(xf*p,delta/4.0))
		await process_frame
	root.push_input(_touch(xf*(start+delta),false))
	await process_frame
	await process_frame


## First seed whose game changes when swiped in dir.
func _seed_where(dir:int)->int:
	for s in range(1,500):
		if bool(Rules.resolve(Rules.new_game(s),dir)["changed"]):
			return s
	return -1


var page_touch_events:int=0


func _count_page_touch(event:InputEvent)->void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		page_touch_events+=1


func _wheel(pos:Vector2)->InputEventMouseButton:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_WHEEL_DOWN
	event.pressed=true
	event.position=pos
	return event


func _run()->void:
	for path in [Progress.FILE_PATH,Main.SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var packed:PackedScene=load("res://scenes/main.tscn")
	var app:Node=packed.instantiate()
	root.add_child(app)
	await process_frame
	var scroll:ScrollContainer=app.scroll_root
	var content:Control=scroll.get_child(0)
	content.custom_minimum_size.y=2000.0
	scroll.gui_input.connect(_count_page_touch)
	await process_frame
	await process_frame
	var board_rect:Rect2=app.board_panel.get_global_rect()
	var centre:Vector2=board_rect.get_center()
	var outside:Vector2=Vector2(24,40)
	expect(not board_rect.has_point(outside),"the outside start point is not on the board")

	# Control 1: a touch drag that starts outside the board still reaches the page.
	scroll.scroll_vertical=0
	app.qa_reset(1)
	page_touch_events=0
	await _gesture(outside,Vector2(0,-SWIPE_PX))
	expect(page_touch_events>0,"control: a drag from outside the board reaches the page's scroll container")
	# Control 2: the page can scroll in this harness (mouse wheel), so the offset checks below mean something.
	scroll.scroll_vertical=0
	root.push_input(_wheel(root.get_final_transform()*outside))
	await process_frame
	await process_frame
	expect(scroll.scroll_vertical>0,"control: the mouse wheel scrolls the page in this harness")

	# Spec sequence: scroll at 0, press on the board, drag 140 px down, release.
	var down_seed:int=_seed_where(Rules.DOWN)
	scroll.scroll_vertical=0
	app.qa_reset(down_seed)
	var moves_before:int=int(app.game["moves"])
	var cells_before:String=Rules.signature(app.game["cells"])
	page_touch_events=0
	await _gesture(centre,Vector2(0,SWIPE_PX))
	expect(int(app.game["moves"])==moves_before+1 and Rules.signature(app.game["cells"])!=cells_before,
		"a board drag 140 px down makes a move")
	expect(page_touch_events==0,"a board drag never reaches the page's scroll container")
	expect(scroll.scroll_vertical==0,"a board drag 140 px down leaves the page at offset 0")

	# Same gesture to the right, with the page scrolled so any page scroll would show.
	var right_seed:int=_seed_where(Rules.RIGHT)
	scroll.scroll_vertical=120
	app.qa_reset(right_seed)
	moves_before=int(app.game["moves"])
	page_touch_events=0
	await _gesture(centre,Vector2(SWIPE_PX,0))
	expect(int(app.game["moves"])==moves_before+1,"a board drag 140 px right makes a move")
	expect(page_touch_events==0 and scroll.scroll_vertical==120,"a board drag 140 px right leaves the page alone (offset 120)")

	# Upward board drag at the same offset.
	scroll.scroll_vertical=120
	app.qa_reset(down_seed)
	page_touch_events=0
	await _gesture(centre,Vector2(0,-SWIPE_PX))
	expect(page_touch_events==0 and scroll.scroll_vertical==120,"an upward board drag leaves the page alone (offset 120)")

	# A drag that starts outside the board does not make a move.
	scroll.scroll_vertical=0
	app.qa_reset(down_seed)
	moves_before=int(app.game["moves"])
	await _gesture(outside,Vector2(0,SWIPE_PX))
	expect(int(app.game["moves"])==moves_before,"a drag that starts outside the board makes no move")

	app.queue_free()
	await process_frame
	for path in [Progress.FILE_PATH,Main.SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Touch: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
