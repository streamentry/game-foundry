extends SceneTree

func _initialize():
	var destination = OS.get_cmdline_user_args()[0]
	var pack = PCKPacker.new()
	if pack.pck_start(destination)!=OK:
		quit(1)
		return
	var files = ["main.tscn","project.godot"]
	for dir in ["scripts","scripts/telemetry"]:
		for path in DirAccess.get_files_at("res://"+dir):
			if path.ends_with(".gd"): files.append(dir.path_join(path))
	for path in files:
		if pack.add_file("res://"+path,"res://"+path)!=OK:
			printerr(path)
			quit(1)
			return
	quit(int(pack.flush()!=OK))
