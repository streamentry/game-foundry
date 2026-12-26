extends SceneTree
var errors = 0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func run():
	var path = ProjectSettings.get_setting("application/config/icon","")
	var texture = ResourceLoader.load(path) if ResourceLoader.exists(path) else null
	check(texture is Texture2D and texture.get_width()>0 and texture.get_height()>0,"packaged icon")
	print("Packaged icon check: ",path)
	var ui = load("res://main.tscn").instantiate()
	ui.save_path = "user://round-check.dat"
	DirAccess.remove_absolute(ui.save_path)
	root.add_child(ui)
	ui.set_process(false)
	var mode = ui.mode
	check(ui.solo==mode and mode==int(OS.get_cmdline_user_args()[0]),"direct entry")
	await process_frame
	await process_frame
	check(ui.buttons.size()>0,"draw")
	match mode:
		0:
			ui.tap(ui.mid)
			var steered = false
			for i in 4200:
				if ui.g.flight>0 and ui.g.pulse and ui.g.flight<3.0:
					ui.tap(ui.mid+ui.g.nearest())
					steered = true
				ui._process(1.0/120)
				if ui.g.result!="":
					break
			check(steered and ui.g.result!="","boost and finish")
		1:
			ui.act("hint")
			check(ui.g.hint_index==0,"hint")
			ui.tap(ui.cell(ui.g.mirrors[0]))
			ui.act("undo")
			check(ui.g.slopes[0]==1,"undo")
			ui.tap(ui.cell(ui.g.mirrors[0]))
			ui.act("play")
			for i in 30:
				ui._process(0.1)
			check(ui.won(),"quarry win")
		2:
			for i in 12:
				ui.act("play")
				ui.tap(ui.mid+Vector2(80,0))
				check(ui.g.fins==1,"steer")
				for step in 45:
					ui._process(0.1)
				if ui.g.result!="":
					break
				if ui.g.phase=="choice":
					ui.act("bank")
				if ui.g.result!="":
					break
			check(ui.g.result!="","dive end")
	await process_frame
	await process_frame
	check(ui.won(),"packaged stage one victory")
	print(ui.NAMES[mode]," / ",ui.g.result)
	ui.tap(Vector2(195,ui.h/2+90))
	check(ui.g.result=="" and ui.g.level==2,"next round")
	if errors==0:
		print("Pack round passed")
	ui.free()
	DirAccess.remove_absolute("user://round-check.dat")
	quit(int(errors>0))
