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
		list.get_child(0).get_child(i).pressed.emit()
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
