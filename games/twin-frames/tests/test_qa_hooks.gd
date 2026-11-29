extends SceneTree
## QA hooks used by tools/qa_capture.gd and the iOS simulator autoplay:
## the autoplay is inert without QA_AUTOPLAY, qa_reset is deterministic and
## never writes the save, qa_play_moves uses the normal move path, and the
## text size control scales every font with a 16 px floor at 100%.
const Main = preload("res://scripts/main.gd")
const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog: SceneTreeTimer = create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("QA hook test watchdog: the run did not finish")
        quit(1))
    call_deferred("_run")


func _base_fonts(node: Node, out: Array) -> Array:
    for child in node.get_children():
        if child.has_meta("base_font"):
            out.append(child)
        _base_fonts(child, out)
    return out


func _run() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))

    # Autoplay decision: only debug builds, only a positive integer.
    expect(Main.autoplay_moves(false, "5") == 0, "a release build never autoplays")
    expect(Main.autoplay_moves(true, "") == 0, "an empty QA_AUTOPLAY is inert")
    expect(Main.autoplay_moves(true, "abc") == 0, "a non-numeric QA_AUTOPLAY is inert")
    expect(Main.autoplay_moves(true, "0") == 0 and Main.autoplay_moves(true, "-3") == 0, "zero or negative QA_AUTOPLAY is inert")
    expect(Main.autoplay_moves(true, "7") == 7, "a positive QA_AUTOPLAY sets the move count")

    var packed: PackedScene = load("res://scenes/main.tscn")
    var scene: Control = packed.instantiate()
    root.add_child(scene)
    await process_frame
    await process_frame
    if OS.get_environment("QA_AUTOPLAY") == "":
        expect(not bool(scene.get("autoplay_started")), "without QA_AUTOPLAY the scene does not autoplay")
        expect(bool(scene.get("persist")), "without QA_AUTOPLAY no QA reset has run")
    else:
        print("Note: QA_AUTOPLAY is set in this environment; the absent-variable check was skipped.")

    # Deterministic reset that keeps the saved best.
    scene.set("best", 77)
    scene.qa_reset(20261129)
    var first_a: Array = (scene.get("state") as Dictionary)["a"].duplicate()
    var first_b: Array = (scene.get("state") as Dictionary)["b"].duplicate()
    expect(int(scene.get("state")["moves"]) == 0 and int(scene.get("state")["score"]) == 0, "qa_reset starts a fresh run")
    expect((scene.get("state")["history"] as Array).is_empty(), "qa_reset clears undo history")
    expect(int(scene.get("best")) == 77, "qa_reset keeps the saved best score")
    scene.qa_play_moves(9)
    scene.qa_reset(20261129)
    expect((scene.get("state")["a"] as Array) == first_a and (scene.get("state")["b"] as Array) == first_b, "qa_reset with the same seed gives the same board")

    # QA runs never write the save file, even after moves and settings.
    scene.qa_set_text_scale(1.25)
    scene.qa_play_moves(5)
    expect(not FileAccess.file_exists(Progress.FILE_PATH), "QA runs never write the save file")

    # qa_play_moves makes the requested number of changing moves through the normal path.
    scene.qa_reset(20261129)
    scene.qa_play_moves(12)
    expect(int(scene.get("state")["moves"]) == 12 or bool(scene.get("state")["over"]), "qa_play_moves makes 12 changing moves")
    expect(int(scene.get("state")["history"].size()) == 12 or bool(scene.get("state")["over"]), "each QA move goes through undo history")

    # Text size: 100%, 125%, 150% scale every font; an unsupported value is 100%.
    var status: Label = scene.get("status_label")
    scene.qa_set_text_scale(1.5)
    expect(is_equal_approx(float(scene.get("text_scale")), 1.5), "the 150% text size applies")
    expect(status.get_theme_font_size("font_size") == 24, "a 16 px label is 24 px at 150%")
    scene.qa_set_text_scale(1.25)
    expect(status.get_theme_font_size("font_size") == 20, "a 16 px label is 20 px at 125%")
    scene.qa_set_text_scale(2.0)
    expect(is_equal_approx(float(scene.get("text_scale")), 1.0), "an unsupported text size falls back to 100%")
    expect(status.get_theme_font_size("font_size") == 16, "at 100% the status text is 16 px")

    var floor_ok: bool = true
    var scaled_ok: bool = true
    scene.qa_set_text_scale(1.5)
    for node in _base_fonts(scene, []):
        var base: int = int(node.get_meta("base_font"))
        if base < 16:
            floor_ok = false
        if int(node.call("get_theme_font_size", "font_size")) != roundi(float(base) * 1.5):
            scaled_ok = false
    expect(scaled_ok, "every base-sized control follows the 150% text size")
    scene.qa_set_text_scale(1.0)
    for node in _base_fonts(scene, []):
        if int(node.get_meta("base_font")) < 16:
            floor_ok = false
    expect(floor_ok, "every base font is at least 16 px")

    # The three size buttons: one selected, each named.
    var sizes: Array = scene.get("text_size_buttons")
    expect(sizes.size() == 3, "the Text size control offers three sizes")
    var selected: int = 0
    for button in sizes:
        if (button as Button).button_pressed:
            selected += 1
        expect((button as Button).custom_minimum_size.y >= 48, "text size buttons are at least 48 px tall")
    expect(selected == 1, "exactly one text size is selected")

    print("QA hooks: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
