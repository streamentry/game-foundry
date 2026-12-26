extends SceneTree
var errors = 0
func _initialize():
	call_deferred("run")
func check(v,label):
	if not v:
		printerr("FAIL ",label)
		errors+=1
func run():
	# Source tests can run before import. In a PCK the icon must resolve in isolation.
	if OS.get_cmdline_user_args().has("packed"):
		var path = ProjectSettings.get_setting("application/config/icon","")
		var texture = ResourceLoader.load(path) if ResourceLoader.exists(path) else null
		check(texture is Texture2D and texture.get_width()>0 and texture.get_height()>0,"packaged icon")
		print("Packaged icon check: ",path)
	var scene = load("res://main.tscn")
	var ui = scene.instantiate()
	ui.file="user://e2e.db"
	DirAccess.remove_absolute(ui.file)
	root.add_child(ui)
	ui.set_process(false)
	var stamps = []
	for n in range(1,25):
		ui.begin(n)
		var tag = ""
		match ui.title:
			"Rain Garden": tag=str([ui.plans,ui.rocks])
			"Stone Passage": tag=str([ui.terrain,ui.target])
			"Porcelain Studio": tag=str(ui.order)
		check(tag not in stamps,["duplicate",n])
		stamps.append(tag)
		check(not ui.solved(),["empty",n])
		var first = ui.suggestion()
		ui.action("hint")
		ui.undo()
		check(ui.suggestion()==first,["undo",n])
		for i in 60:
			if ui.done: break
			var a = ui.suggestion()
			if a==null or (a is String and a=="back"):
				check(false,["bad solution",n,i])
				break
			ui.queue_redraw()
			await process_frame
			await process_frame
			var before = ui.score()
			match ui.title:
				"Rain Garden":
					ui.press(ui.spot(a,ui.paths[ui.active].size()))
				"Stone Passage":
					ui.press(Vector2(57+a*91,ui.h-111))
				"Porcelain Studio":
					var picked = false
					for index in 4:
						var m = ui.MASKS[index]
						if m not in ui.masks: continue
						for j in 6:
							if m==a[0]:
								ui.press(Vector2(108+index*57,ui.mid.y+95))
								for shift in j:
									ui.press(Vector2(346,ui.mid.y+95))
								picked=true
								break
							m=ui.shift_mask(m)
						if picked: break
					ui.press(Vector2(47+74*a[1],ui.mid.y+185))
			if ui.score()!=before+1:
				check(false,["input",n,i])
				break
			if i==0 and n%4==1:
				var copy = scene.instantiate()
				copy.file=ui.file
				root.add_child(copy)
				check(copy.level==n and copy.logbook==ui.logbook and copy.suggestion()==ui.suggestion(),["restore",n])
				copy.free()
		check(ui.solved() and ui.best.has(n),["finish",n])
		if ui.title!="Rain Garden":
			check(ui.score()==ui.par,["par",n])
		ui._process(1.0)
		await process_frame
		await process_frame
		ui.press(Vector2(195,ui.h/2+105))
		check(ui.level==n%24+1,["advance",n])
	ui.begin(1)
	ui.action("Help")
	check(ui.guide.size()>0 and ui.panel=="Help","help")
	ui.action("close")
	ui.action("Paused")
	ui.action("Options")
	ui.action("type")
	ui.action("motion")
	ui.action("close")
	var random = RandomNumberGenerator.new()
	random.seed=876
	var count = 0
	for size in [Vector2(320,568),Vector2(375,667),Vector2(390,844),Vector2(414,896),Vector2(430,932),Vector2(768,1024)]:
		for larger in [false,true]:
			ui.large = larger
			ui.zoom = minf(size.x/390,size.y/700)
			ui.h = minf(850,size.y/ui.zoom)
			ui.mid = Vector2(195,ui.h/2-6)
			for j in 250:
				if j%50==0:
					ui.begin(random.randi_range(1,24))
				ui._process(0.08)
				await process_frame
				var seen = []
				for b in ui.buttons:
					check(Rect2(0,0,390,ui.h).encloses(b[0]),"button clipped")
					check(not seen.any(func(other):return other.intersects(b[0])),"overlap")
					seen.append(b[0])
				ui.press(Vector2(random.randf_range(0,390),random.randf_range(0,ui.h)))
				count+=1
	print(count," randomized taps")
	print(ui.title,": ",ui.best.size()," clears, ",errors," failures")
	DirAccess.remove_absolute(ui.file)
	ui.free()
	quit(int(errors>0))
