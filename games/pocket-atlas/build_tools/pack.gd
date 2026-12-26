extends SceneTree
const Catalog=preload("res://scripts/start.gd")
func _initialize():
	var folder=OS.get_cmdline_user_args()[0]
	for i in 17:
		var name=Catalog.GAMES[i]
		var pack=PCKPacker.new()
		var config=ConfigFile.new()
		var icon=ConfigFile.new()
		var art="res://icons/%02d.svg"%(i+4)
		var dest=folder.path_join(name.replace(" ","")+".pck")
		if config.load("res://project.godot")!=OK or icon.load(art+".import")!=OK or pack.pck_start(dest)!=OK:
			quit(1)
			return
		config.set_value("application","config/name",name)
		config.set_value("application","config/icon",art)
		config.set_value("application","atlas/entry",i)
		var tmp="user://build-%d.godot"%i
		if config.save(tmp)!=OK or pack.add_file("res://project.godot",tmp)!=OK:
			quit(1)
			return
		var files=["res://main.tscn","res://scripts/start.gd","res://scripts/play.gd","res://modes/%02d.gd"%(i+4),art+".import",icon.get_value("remap","path","")]
		for path in DirAccess.get_files_at("res://scripts/telemetry"):
			if path.ends_with(".gd"):files.append("res://scripts/telemetry/"+path)
		for path in files:
			if pack.add_file(path,path)!=OK:
				printerr(path)
				quit(1)
				return
		if pack.flush()!=OK:
			quit(1)
			return
		DirAccess.remove_absolute(tmp)
		print(dest)
	quit()
