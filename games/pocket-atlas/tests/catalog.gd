extends SceneTree

func _initialize():
	call_deferred("exercise")

func exercise():
	var shell=load("res://main.tscn").instantiate()
	root.add_child(shell)
	for i in 17:
		await process_frame
		var list=shell.current
		if not list is ScrollContainer or list.get_child(0).get_child_count()!=17:
			printerr("FAIL catalog screen ",i)
			quit(1)
			return
		await process_frame
		if list.scroll_vertical!=shell.offset:
			printerr("FAIL scroll restoration ",i)
			quit(1)
			return
		var button=list.get_child(0).get_child(i)
		list.ensure_control_visible(button)
		await process_frame
		if not list.get_global_rect().intersects(button.get_global_rect()) or button.get_child(0).texture==null:
			printerr("FAIL inaccessible cover ",i)
			quit(1)
			return
		button.pressed.emit()
		await process_frame
		await process_frame
		if shell.current.slug!=shell.GAMES[i].to_lower().replace(" ","-"):
			printerr("FAIL catalog entry ",i)
			quit(1)
			return
		shell.current.command("Pause")
		shell.current.command("home")
	print("Catalog: 17 entries and returns passed")
	shell.free()
	quit()
