extends SceneTree
const Cove = preload("../scripts/cove.gd")
var errors = 0
var count = 0

func _initialize():
	call_deferred("run")

func run():
	var ui = Cove.new()
	ui.save_path = "user://test-sweep.dat"
	DirAccess.remove_absolute(ui.save_path)
	root.add_child(ui)
	ui.set_process(false)
	var rng = RandomNumberGenerator.new()
	rng.seed = 701
	for size in [Vector2(320,568),Vector2(375,667),Vector2(390,844),Vector2(414,896),Vector2(430,932),Vector2(768,1024)]:
		for large in [false,true]:
			ui.larger = large
			ui.zoom = minf(size.x/390.0,size.y/684.0)
			ui.h = minf(890,size.y/ui.zoom)
			ui.mid = Vector2(195,ui.h/2-9)
			for j in 250:
				if j%25==0:
					ui.select((j/25 as int)%3)
				ui._process(0.1)
				await process_frame
				var rects = []
				for button in ui.buttons:
					var r = button[0]
					if not Rect2(0,0,390,ui.h).encloses(r) or rects.any(func(prev):return prev.intersects(r)):
						errors+=1
					rects.append(r)
				ui.tap(Vector2(rng.randf_range(0,390),rng.randf_range(0,ui.h)))
				count+=1
	ui.free()
	DirAccess.remove_absolute("user://test-sweep.dat")
	print(count," taps, ",errors," layout errors")
	quit(int(errors!=0))
