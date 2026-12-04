extends SceneTree
var failures=0
func check(ok: bool,what: String) -> void:
    if not ok:
        failures+=1
        push_error(what)
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    await process_frame
    var layer: Control = scene.fx_layer
    var before: int = layer.get_child_count()
    check(scene.table.float_points(21, 0, layer, true) == null, "reduced motion returns null")
    check(layer.get_child_count() == before, "reduced motion creates no chip")
    check(scene.table.float_points(0, 1, layer, false) == null, "zero points returns null")
    check(layer.get_child_count() == before, "zero points creates no chip")
    for winner in [0, 1]:
        var chip: Control = scene.table.float_points(21, winner, layer, false)
        check(chip != null, "chip created for winner %d" % winner)
        if chip == null:
            continue
        check(chip.get_parent() == layer, "chip is child of fx_layer for winner %d" % winner)
        var lbl: Label = chip.get_child(0) as Label
        check(lbl != null and lbl.text == "+21", "chip label reads +21 for winner %d" % winner)
        check(chip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "chip ignores mouse for winner %d" % winner)
        await create_timer(0.8).timeout
        check(not is_instance_valid(chip), "chip freed after animation for winner %d" % winner)
        check(layer.get_child_count() == before, "no chip left on fx_layer for winner %d" % winner)
    scene.queue_free()
    await process_frame
    print("Points chip failures: ", failures)
    quit(0 if failures==0 else 1)
