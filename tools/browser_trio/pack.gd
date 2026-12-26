extends SceneTree

func _initialize():
	var destination = OS.get_cmdline_user_args()[0]
	var pack = PCKPacker.new()
	if pack.pck_start(destination)!=OK:
		quit(1)
		return
	# A texture requires both the import remap and its compiled resource.
	var remap = ProjectSettings.get_setting("application/config/icon", "") + ".import"
	var icon = ConfigFile.new()
	if icon.load(remap)!=OK:
		printerr("Import the project before packing: ",remap)
		quit(1)
		return
	var texture = icon.get_value("remap","path","")
	if not texture.begins_with("res://.godot/imported/") or pack.add_file(remap,remap)!=OK or pack.add_file(texture,texture)!=OK:
		printerr("Could not pack ",remap," and ",texture)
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
