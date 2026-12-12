extends SceneTree
const LocalStore = preload("res://local_store.gd")
var failures := 0
var paths: Array[String] = []

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func temp_path(tag: String) -> String:
	var path := "user://test_local_store_%s_%d.cfg" % [tag, randi()]
	paths.append(path)
	return path

func remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _initialize() -> void:
	TranslationServer.set_locale("en")  # tests assert English text
	var missing := temp_path("missing")
	remove_file(missing)
	var store := LocalStore.new(missing)
	store.load_from_disk()
	check(not store.gentle and not store.reduced_motion and store.sound and store.total_freed == 0, "missing file keeps defaults")

	var path := temp_path("roundtrip")
	store = LocalStore.new(path)
	store.gentle = true
	store.reduced_motion = true
	store.sound = false
	store.total_freed = 37
	check(store.save_to_disk(), "save reports success")
	var reloaded := LocalStore.new(path)
	reloaded.load_from_disk()
	check(reloaded.gentle and reloaded.reduced_motion and not reloaded.sound and reloaded.total_freed == 37, "saved values load back identically")

	var garbage := temp_path("garbage")
	write_text(garbage, "not = [valid")
	var broken := LocalStore.new(garbage)
	broken.load_from_disk()
	check(not broken.gentle and not broken.reduced_motion and broken.sound and broken.total_freed == 0, "corrupt file keeps defaults")

	var wrong := temp_path("wrong_types")
	write_text(wrong, "[settings]\ngentle=5\nreduced_motion=\"yes\"\nsound=0\n[journey]\ntotal_freed=\"abc\"\n")
	var typed := LocalStore.new(wrong)
	typed.load_from_disk()
	check(not typed.gentle and not typed.reduced_motion and typed.sound and typed.total_freed == 0, "wrong types keep defaults")

	var negative := temp_path("negative")
	write_text(negative, "[journey]\ntotal_freed=-12\n")
	var clamped := LocalStore.new(negative)
	clamped.load_from_disk()
	check(clamped.total_freed == 0, "negative total clamps to zero")

	var counter := LocalStore.new(temp_path("counter"))
	counter.add_freed(-3)
	check(counter.total_freed == 0, "negative add ignored")
	counter.add_freed(4)
	counter.add_freed(4)
	check(counter.total_freed == 8, "adds accumulate")

	call_deferred("run_scene_checks")

func run_scene_checks() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	check(game.persist == false, "test runs never persist")

	var path := temp_path("scene")
	game.store = LocalStore.new(path)
	game.persist = true
	game.toggle_pace()
	game.toggle_motion()
	game.toggle_sound()
	var saved := LocalStore.new(path)
	saved.load_from_disk()
	check(saved.gentle and saved.reduced_motion and not saved.sound, "settings save when toggled")

	game.restart()
	game.begin_walk()
	for i in 3:
		game.model.add_npc(game.model.player)
	for i in 60:
		game._physics_process(1.0 / 60.0)
	game.release_group()
	game.finish_walk()
	var freed: int = game.model.freed
	check(freed > 0, "walk frees at least one person")
	check(game.store.total_freed == freed, "finished walk adds its freed count")
	game.update_ui()
	game.finish_walk()
	check(game.store.total_freed == freed, "walk is counted once")
	check(game.modal_body.text.contains("Across all your walks: %d" % freed), "end card shows the running total")

	game.restart()
	game.begin_walk()
	for i in 4000:
		if game.model.finished():
			break
		game._physics_process(1.0 / 60.0)
	check(game.model.finished(), "second walk reaches its end")
	check(game.store.total_freed == freed + game.model.freed, "second walk adds to the total")
	var file_total := LocalStore.new(path)
	file_total.load_from_disk()
	check(file_total.total_freed == game.store.total_freed, "running total is saved to disk")

	game.queue_free()
	await process_frame
	for p in paths:
		remove_file(p)
	print("UNFOLLOW local store failures: ", failures)
	quit(1 if failures else 0)
