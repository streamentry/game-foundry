extends SceneTree
## Garden map: pure tile states and chapter maths, then the real scene. Opening the map
## never changes progress, a locked garden cannot be entered, an unlocked one jumps to
## that garden and closes the map, and the map is unavailable while today's board is open.

const DailyBoard = preload("res://scripts/daily_board.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const GardenMap = preload("res://scripts/garden_map.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(90.0)
    watchdog.timeout.connect(func() -> void:
        push_error("garden map test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _states(tiles: Array) -> Array:
    var out: Array = []
    for tile in tiles:
        out.append(tile["state"])
    return out


## The map button for a garden, found by its accessible name ("Garden 7, Solved").
func _tile(app, index: int) -> Button:
    for child in app.map_grid.get_children():
        if (child as Button).accessibility_name.begins_with("Garden %d," % (index + 1)):
            return child as Button
    return null


func _named_button(root_node: Node, text: String) -> Button:
    for node in root_node.find_children("*", "Button", true, false):
        if str((node as Button).text) == text:
            return node as Button
    return null


func _run() -> void:
    _clean()

    # Pure rules.
    expect(GardenMap.chapter_count(Factory.COUNT) == 10, "100 gardens make 10 chapters")
    expect(GardenMap.chapter_count(25) == 3, "25 gardens make 3 chapters")
    expect(GardenMap.clamp_chapter(-3, 100) == 0, "chapter clamps to the first")
    expect(GardenMap.clamp_chapter(42, 100) == 9, "chapter clamps to the last")

    var fresh: Array = GardenMap.chapter_tiles(0, 100, 1, 0, false)
    expect(fresh.size() == 10, "a chapter has ten tiles")
    expect(_states(fresh) == ["current", "locked", "locked", "locked", "locked",
        "locked", "locked", "locked", "locked", "locked"], "fresh chapter: 1 here, rest locked")
    expect(fresh[0]["word"] == "Here" and fresh[0]["number"] == 1, "tile 1 reads Here")
    expect(fresh[1]["word"] == "Locked", "tile 2 reads Locked")

    var mid: Array = GardenMap.chapter_tiles(1, 100, 15, 12, false)
    expect(_states(mid) == ["solved", "solved", "current", "solved", "open",
        "locked", "locked", "locked", "locked", "locked"], "chapter 2 after 15 unlocked, here at 12")
    expect(GardenMap.tile_state(12, 15, 12, true) == "solved", "finished current garden shows solved")
    expect(GardenMap.tile_state(14, 15, 12, true) == "open", "newest unlocked garden is open")
    expect(GardenMap.tile_state(15, 15, 12, false) == "locked", "garden past unlocked is locked")
    expect(GardenMap.can_enter(14, 15), "an open garden can be entered")
    expect(GardenMap.can_enter(0, 15), "a solved garden can be entered")
    expect(not GardenMap.can_enter(15, 15), "a locked garden cannot be entered")
    expect(not GardenMap.can_enter(-1, 15), "a negative garden cannot be entered")
    expect(GardenMap.state_word("solved") == "Solved" and GardenMap.state_word("open") == "Open",
        "state words are translated")
    expect(GardenMap.state_word("bogus") == "", "unknown state has no word")
    var last: Array = GardenMap.chapter_tiles(9, 100, 100, 99, false)
    expect(last[0]["number"] == 91 and last[9]["number"] == 100, "last chapter numbers 91..100")

    # Scene: the real main scene.
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame

    expect(not app.map_overlay.visible, "map starts closed")
    expect(app.map_overlay.mouse_filter == Control.MOUSE_FILTER_STOP, "open map blocks taps to the board")
    expect(app.map_button != null and not app.map_button.disabled, "garden map button is available")

    app.map_button.pressed.emit()
    await process_frame
    expect(app.map_overlay.visible, "garden map opens")
    expect(app.map_grid.get_child_count() == 10, "map shows ten tiles")
    expect(_tile(app, 0).get_meta("current", false), "map starts on the current garden")
    expect(_tile(app, 1).disabled, "locked garden tile is disabled")
    expect(_tile(app, 0).accessibility_name == "Garden 1, Here", "tile accessibility name")
    expect(app.map_prev_chapter.disabled, "first chapter has no previous")
    expect(not app.map_next_chapter.disabled, "chapter 1 can go next")

    # Browsing a chapter never changes progress.
    var before: Dictionary = app.state.duplicate(true)
    app._map_next_chapter()
    await process_frame
    expect(app.map_chapter == 1, "next chapter browses")
    expect(app.state == before, "browsing chapters changes nothing")
    expect(_tile(app, 10).disabled, "garden 11 is locked in chapter 2")
    app._map_previous_chapter()

    # Closing changes nothing.
    _named_button(app.map_overlay, "Close").pressed.emit()
    await process_frame
    expect(not app.map_overlay.visible, "close hides the map")
    expect(app.state == before, "close leaves progress unchanged")

    # Unlock more gardens, then jump forward to one of them.
    app.state["unlocked"] = 15
    app._save()
    app._open_map()
    await process_frame
    app._map_next_chapter()
    await process_frame
    expect(not _tile(app, 13).disabled and _tile(app, 13).accessibility_name == "Garden 14, Solved",
        "garden 14 is solved and enterable")
    expect(_tile(app, 14).accessibility_name == "Garden 15, Open", "garden 15 is open")
    expect(_tile(app, 15).disabled, "garden 16 stays locked")
    _tile(app, 13).pressed.emit()
    await process_frame
    expect(app.state["level"] == 13, "tapping an unlocked garden jumps to it")
    expect(not app.map_overlay.visible, "jumping closes the map")
    expect(app.state["unlocked"] == 15, "jumping keeps the unlocked count")
    expect(app.get_viewport().gui_get_focus_owner() == app.cell_buttons[0], "focus returns to the board")
    var saved: Dictionary = Progress.load_saved()
    expect(int(saved["level"]) == 13, "the jump is saved")

    # Tapping the garden already on the board only closes the map and keeps the board.
    var rect: Array = Factory.solution(13)[0]
    app._place(rect)
    expect(app.state["rectangles"].size() == 1, "a rectangle is placed on garden 14")
    app._open_map()
    await process_frame
    _tile(app, 13).pressed.emit()
    await process_frame
    expect(app.state["level"] == 13 and app.state["rectangles"].size() == 1,
        "tapping the current garden keeps its rectangles")

    # Locked gardens cannot be entered even if pressed directly.
    var locked_before: int = int(app.state["level"])
    app._choose_garden(15)
    expect(app.state["level"] == locked_before, "a locked garden cannot be entered")

    # Daily board: the map is unavailable.
    app._toggle_daily()
    await process_frame
    expect(app.map_button.disabled, "map button is disabled on today's board")
    app._open_map()
    await process_frame
    expect(not app.map_overlay.visible, "map does not open on today's board")
    app._toggle_daily()
    await process_frame
    expect(not app.map_button.disabled, "map button returns after today's board")

    app.queue_free()
    await process_frame
    _clean()
    print("garden map checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
