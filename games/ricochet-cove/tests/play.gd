extends SceneTree
const Cove = preload("../scripts/cove.gd")
var errors = 0

func check(ok,label):
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func _initialize():
	call_deferred("run")

func run():
	var ui = Cove.new()
	ui.save_path = "user://test-round.dat"
	DirAccess.remove_absolute(ui.save_path)
	root.add_child(ui)
	ui.set_process(false)
	for idx in 3:
		ui.games[idx] = Cove.TYPES[idx].new()
	for i in 3:
		ui.select(i)
		ui.act("reset")
		ui.queue_redraw()
		await process_frame
		await process_frame
		ui.tap(Vector2(36,90))
		check(ui.sheet=="Help","help")
		ui.queue_redraw()
		await process_frame
		await process_frame
		ui.tap(Vector2(195,ui.h/2+160))
		check(ui.sheet=="","resume")
		ui.act("Options")
		ui.act("text")
		ui.queue_redraw()
		await process_frame
		ui.act("close")
		ui.act("play")
		for j in 5:
			ui._process(0.08)
		ui.save()
		var prior = ui.snapshot()
		var copy = Cove.new()
		copy.save_path = ui.save_path
		root.add_child(copy)
		copy.set_process(false)
		check(copy.snapshot()==prior,["restore",i])
		copy.free()
		ui.act("Paused")
		var before = var_to_bytes(ui.snapshot())
		ui._process(0.1)
		check(before==var_to_bytes(ui.snapshot()),"pause")
		ui.act("close")
		ui.act("reset")
		match i:
			0:
				ui.act("play")
				for j in 400:
					ui._process(0.1)
				check(ui.g.result!="","tide end")
			1:
				ui.tap(ui.cell(ui.g.mirrors[0]))
				ui.act("play")
				for j in 50:
					ui._process(0.1)
				check(ui.won(),"quarry win")
			2:
				for j in 12:
					ui.act("play")
					for k in 45:
						ui._process(0.1)
					if ui.g.result!="":
						break
				check(ui.g.result!="","diver end")
		ui.queue_redraw()
		await process_frame
		await process_frame
		ui.act("next")
		check(ui.g.result=="","restart")
		ui.act("stages")
		ui.act("stage_1")
		ui.act("change")
		check(ui.g.level==1,"select")
	var f = FileAccess.open(ui.save_path,FileAccess.WRITE)
	f.store_buffer("damaged save test".to_utf8_buffer())
	f.close()
	var recovery = Cove.new()
	recovery.save_path = ui.save_path
	root.add_child(recovery)
	check(recovery.mode==0 and recovery.g.shots==5,"damaged save")
	recovery.free()
	DirAccess.remove_absolute(ui.save_path)
	ui.free()
	print("Play checks: ",errors," failures")
	quit(int(errors!=0))
