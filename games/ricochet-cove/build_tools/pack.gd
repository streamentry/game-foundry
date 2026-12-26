extends SceneTree

# Store text resources directly. No imported assets, secrets or editor cache.
func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path():
		printerr("Pass one absolute output directory after --")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var names = ["Tidewheel","LanternQuarry","PearlDiver"]
	for i in 3:
		var cfg = ConfigFile.new()
		var pack = PCKPacker.new()
		var temp = "user://build-%d.godot"%i
		if cfg.load("res://project.godot")!=OK or pack.pck_start(args[0].path_join(names[i]+".pck"))!=OK:
			quit(1)
			return
		cfg.set_value("application","config/name",names[i])
		cfg.set_value("application","cove/solo",i)
		if cfg.save(temp)!=OK or pack.add_file("res://project.godot",temp)!=OK:
			quit(1)
			return
		var files = ["main.tscn"]
		for folder in ["scripts","scripts/telemetry"]:
			for path in DirAccess.get_files_at("res://"+folder):
				if path.ends_with(".gd"):
					files.append(folder.path_join(path))
		for path in files:
			if pack.add_file("res://"+path,"res://"+path)!=OK:
				printerr(path)
				quit(1)
				return
		if pack.flush()!=OK:
			quit(1)
			return
		DirAccess.remove_absolute(temp)
		print("Built ",names[i])
	quit()
