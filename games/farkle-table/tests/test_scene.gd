extends SceneTree
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    var ok = scene.page != null and scene.page.get_child_count() > 2
    scene.queue_free()
    await process_frame
    quit(0 if ok else 1)
