extends SceneTree
## Debug autoplay for the iOS simulator: inert without QA_AUTOPLAY, and when set
## it makes real touch swipes and writes user://qa_autoplay_done.txt.
const Main=preload("res://scripts/main.gd")
const Settings=preload("res://scripts/settings.gd")
const Progress=preload("res://scripts/progress.gd")

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _wipe_files()->void:
	for path in [Main.AUTOPLAY_DONE_PATH,Progress.FILE_PATH,Progress.FILE_PATH+".tmp",Main.SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run()->void:
	_wipe_files()
	var packed:PackedScene=load("res://scenes/main.tscn")

	OS.unset_environment("QA_AUTOPLAY")
	var quiet:Node=packed.instantiate()
	root.add_child(quiet)
	await process_frame
	await create_timer(1.0).timeout
	expect(quiet.autoplay_moves==0,"autoplay is off when QA_AUTOPLAY is absent")
	expect(int(quiet.game["moves"])==0,"no moves are made when QA_AUTOPLAY is absent")
	expect(not FileAccess.file_exists(Main.AUTOPLAY_DONE_PATH),"no autoplay report when QA_AUTOPLAY is absent")
	quiet.queue_free()
	await process_frame

	# Active: three moves, then sixty (more than one seed can last, so the restart path runs).
	for wanted in [3, 60]:
		OS.set_environment("QA_AUTOPLAY",str(wanted))
		var active:Node=packed.instantiate()
		root.add_child(active)
		await process_frame
		expect(active.autoplay_moves==wanted,"QA_AUTOPLAY=%d asks for %d moves" % [wanted,wanted])
		var waited:float=0.0
		while not FileAccess.file_exists(Main.AUTOPLAY_DONE_PATH) and waited<120.0:
			await create_timer(0.25).timeout
			waited+=0.25
		expect(FileAccess.file_exists(Main.AUTOPLAY_DONE_PATH),"autoplay writes its report file (%d moves)" % wanted)
		if FileAccess.file_exists(Main.AUTOPLAY_DONE_PATH):
			var text:String=FileAccess.get_file_as_string(Main.AUTOPLAY_DONE_PATH)
			expect(text=="moves=%d" % wanted,"autoplay reports moves=%d (got '%s')" % [wanted,text])
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Main.AUTOPLAY_DONE_PATH))
		expect(not FileAccess.file_exists(Progress.FILE_PATH),"autoplay (QA mode) does not write progress")
		OS.unset_environment("QA_AUTOPLAY")
		active.queue_free()
		await process_frame
	_wipe_files()
	print("Autoplay: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
