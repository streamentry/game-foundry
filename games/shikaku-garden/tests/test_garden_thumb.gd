extends SceneTree
## Garden thumbnails: every solution covers its garden exactly once with one bed per clue,
## and in the real map only solved gardens carry a thumbnail. Locked, open and current
## gardens never show their solution.

const DailyBoard = preload("res://scripts/daily_board.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const GardenThumb = preload("res://scripts/garden_thumb.gd")
const GardenMap = preload("res://scripts/garden_map.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("garden thumb test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _tile(app, index: int) -> Button:
    for child in app.map_grid.get_children():
        if (child as Button).accessibility_name.begins_with("Garden %d," % (index + 1)):
            return child as Button
    return null


func _has_thumb(button: Button) -> bool:
    for child in button.get_children():
        if child.get_script() == GardenThumb:
            return true
    return false


func _run() -> void:
    _clean()

    # Every solution fills its garden with one bed per clue.
    var bad_cover: Array = []
    for index in range(Factory.COUNT):
        var puzzle: Dictionary = Factory.make(index)
        var n: int = int(puzzle["size"])
        var result: Dictionary = GardenThumb.thumb_cells(n, Factory.solution(index))
        if int(result["covered"]) != n * n or bool(result["overlap"]) \
                or int(result["beds"]) != puzzle["clues"].size():
            bad_cover.append(index + 1)
    expect(bad_cover.is_empty(), "every solution covers its garden once with one bed per clue; bad: %s"
        % str(bad_cover))

    # The counter itself: a hole and an overlap are both caught.
    var holed: Dictionary = GardenThumb.thumb_cells(2, [[0, 0, 1, 2]])
    expect(int(holed["covered"]) == 2 and not bool(holed["overlap"]), "a partial cover counts its squares")
    var doubled: Dictionary = GardenThumb.thumb_cells(2, [[0, 0, 2, 2], [0, 0, 1, 1]])
    expect(bool(doubled["overlap"]), "a square covered twice is an overlap")

    # Scene: the real map with garden 1 solved, garden 15 open, garden 16 locked.
    var scene: PackedScene = load("res://scenes/main.tscn")
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame
    app.state["unlocked"] = 15
    Progress.change_level(app.state, 2)
    app._save()
    app._load_puzzle()
    app._open_map()
    await process_frame

    expect(app.map_grid.columns == 4, "map uses four columns")
    var row_width: int = app.map_grid.columns * int(GardenThumb.TILE_SIZE.x) \
        + (app.map_grid.columns - 1) * 8
    expect(row_width <= 375 - 36, "four tiles fit a 375 px phone with margins")

    expect(_has_thumb(_tile(app, 0)), "solved garden 1 shows its thumbnail")
    expect(_tile(app, 0).accessibility_name == "Garden 1, Solved", "solved tile keeps its name")
    expect(not _has_thumb(_tile(app, 2)), "current unfinished garden 3 shows no thumbnail")

    # Every chapter: a thumbnail exists exactly for solved tiles, never for locked ones.
    var locked_with_thumb: Array = []
    var solved_without: Array = []
    var solved_count: int = 0
    for chapter in range(GardenMap.chapter_count(Factory.COUNT)):
        app.map_chapter = chapter
        app._refresh_map()
        await process_frame
        for child in app.map_grid.get_children():
            var button: Button = child as Button
            var solved: bool = button.accessibility_name.ends_with(", Solved")
            if solved:
                solved_count += 1
            if button.disabled and _has_thumb(button):
                locked_with_thumb.append(button.accessibility_name)
            if solved != _has_thumb(button):
                solved_without.append(button.accessibility_name)
    expect(locked_with_thumb.is_empty(), "locked gardens never have a thumbnail: %s" % str(locked_with_thumb))
    expect(solved_without.is_empty(), "thumbnails exist exactly for solved gardens: %s" % str(solved_without))
    expect(solved_count == 13, "gardens 1 to 14 except the current garden 3 are solved (found %d)" % solved_count)

    # Every part of a solved tile stays inside it, clear of the buttons above, and below the picture.
    app.map_chapter = 0
    app._refresh_map()
    for i in range(3):
        await process_frame
    var solved_tile: Button = _tile(app, 0)
    var frame: Rect2 = solved_tile.get_global_rect()
    var picture: Control = null
    var strip: Control = null
    for part in solved_tile.get_children():
        expect(frame.encloses((part as Control).get_global_rect()), "%s stays inside its tile" % part.get_class())
        if part is Panel:
            strip = part
        else:
            picture = part
    expect(picture.size.y >= 48.0, "the picture is large enough to see (%.0f px)" % picture.size.y)
    expect(picture.get_global_rect().end.y <= strip.get_global_rect().position.y, "the words do not cover the picture")
    var words: Label = strip.get_child(0)
    expect(words.get_minimum_size().y <= strip.size.y, "both lines fit the strip (%.0f of %.0f px)" % [words.get_minimum_size().y, strip.size.y])

    # A tap on the picture itself opens that garden.
    for pressed in [true, false]:
        var tap := InputEventMouseButton.new()
        tap.button_index = MOUSE_BUTTON_LEFT
        tap.pressed = pressed
        tap.position = picture.get_global_rect().get_center()
        tap.global_position = tap.position
        root.push_input(tap, true)
    await process_frame
    expect(int(app.state["level"]) == 0 and not app.map_overlay.visible, "a tap on the picture opens garden 1")
    app._open_map()

    # Open, not solved: garden 15 has no solution shown.
    app.map_chapter = 1
    app._refresh_map()
    await process_frame
    expect(_tile(app, 14).accessibility_name == "Garden 15, Open", "garden 15 is open")
    expect(not _has_thumb(_tile(app, 14)), "open garden 15 shows no thumbnail")
    expect(not _has_thumb(_tile(app, 15)), "locked garden 16 shows no thumbnail")

    app.queue_free()
    await process_frame
    _clean()
    print("garden thumb checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
