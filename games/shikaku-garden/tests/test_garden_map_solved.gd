extends SceneTree
## Garden map solved state: a garden finished in the saved milestones stays "solved" after
## the player leaves it, even when it is the last garden. Old saves (no finished list) keep
## the tiles they had before. Malformed milestone data is ignored without errors.

const GardenMap = preload("res://scripts/garden_map.gd")
const TEST_PATH := "user://garden_map_solved_test.json"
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
        push_error("garden map solved test watchdog")
        quit(1))
    call_deferred("_run")


func _states(tiles: Array) -> Array:
    var out: Array = []
    for tile in tiles:
        out.append(tile["state"])
    return out


## The rule as it was before the finished list existed, kept here as the reference for old saves.
func _legacy_state(index: int, unlocked: int, level: int, level_complete: bool) -> String:
    if index == level:
        return "solved" if level_complete else "current"
    if index < unlocked - 1:
        return "solved"
    if index < unlocked:
        return "open"
    return "locked"


func _write_text(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file != null:
        file.store_string(text)
        file.close()


func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
    _remove(TEST_PATH)

    # The bug: the last garden (index 99) was solved, then left. Without the list it reads
    # "open" (the unlock count alone cannot tell); with the list it reads "solved".
    expect(GardenMap.tile_state(99, 100, 0, false) == "open",
        "last garden reads open without the finished list")
    expect(GardenMap.tile_state(99, 100, 0, false, {99: true}) == "solved",
        "last garden reads solved once it is in the finished list")
    var last_chapter: Array = GardenMap.chapter_tiles(9, 100, 100, 0, false, {99: true})
    expect(last_chapter[9]["state"] == "solved" and last_chapter[9]["word"] == "Solved",
        "last garden tile reads Solved in the chapter")
    expect(GardenMap.chapter_tiles(9, 100, 100, 0, false)[9]["state"] == "open",
        "last garden tile reads Open without the finished list")

    # Newest unlocked garden: solved only with the list.
    expect(GardenMap.tile_state(14, 15, 12, true) == "open", "newest unlocked garden is open")
    expect(GardenMap.tile_state(14, 15, 12, true, {14: true}) == "solved",
        "newest unlocked garden is solved when finished")

    # The garden on the board stays "current" until it is complete, even if finished before.
    expect(GardenMap.tile_state(12, 15, 12, false, {12: true}) == "current",
        "current garden stays current although finished before")
    expect(GardenMap.tile_state(12, 15, 12, true, {12: true}) == "solved",
        "current garden that is complete reads solved")

    # Gardens at or past unlocked stay locked whatever the list says.
    expect(GardenMap.tile_state(15, 15, 12, false, {15: true}) == "locked",
        "garden past unlocked stays locked despite the finished list")
    expect(GardenMap.tile_state(20, 15, 12, false, {20: true}) == "locked",
        "far garden past unlocked stays locked despite the finished list")

    # Only garden 1 is unlocked; the list names garden 4 (past unlocked) and garden 1 (unlocked).
    var only_first: Array = GardenMap.chapter_tiles(0, 100, 1, 0, false, {3: true, 0: true})
    expect(_states(only_first) == ["current", "locked", "locked", "locked", "locked",
        "locked", "locked", "locked", "locked", "locked"],
        "finished gardens past unlocked stay locked in the chapter")

    # Old saves: an empty list gives exactly the old tiles, over a sweep of chapters, unlocked
    # counts and levels.
    var unlocked_values: Array = [1, 2, 15, 99, 100]
    var level_values: Array = [0, 1, 14, 98, 99]
    var sweep_ok: bool = true
    var sweep_messages: Array = []
    for chapter in range(10):
        for unlocked in unlocked_values:
            for level in level_values:
                for complete in [false, true]:
                    var plain: Array = GardenMap.chapter_tiles(chapter, 100, unlocked, level, complete)
                    var empty: Array = GardenMap.chapter_tiles(chapter, 100, unlocked, level, complete, {})
                    if plain != empty:
                        sweep_ok = false
                        sweep_messages.append("no-arg differs: %d %d %d" % [chapter, unlocked, level])
                    for tile in plain:
                        var expected: String = _legacy_state(tile["index"], unlocked, level, complete)
                        if tile["state"] != expected:
                            sweep_ok = false
                            sweep_messages.append("garden %d unlocked %d level %d" % [tile["index"], unlocked, level])
    expect(sweep_ok, "empty finished list matches the old rule over the sweep: " + str(sweep_messages.slice(0, 3)))

    # finished_from: plain integers in range are kept, everything else is ignored.
    expect(GardenMap.finished_from({"solved": ["0", "17", "99"]}, 100) == {0: true, 17: true, 99: true},
        "plain integer strings in range are kept")
    expect(GardenMap.finished_from({"solved": ["100", "-1", "12.5", "abc", "", "1e2", "+5", "007"]}, 100) == {},
        "out-of-range, fractional, non-numeric and non-canonical strings are ignored")
    expect(GardenMap.finished_from({"solved": [5, 12.0, null, true, ["3"]]}, 100) == {},
        "non-string entries are ignored")
    expect(GardenMap.finished_from({"solved": ["4", 4, "bad", "4"]}, 100) == {4: true},
        "valid entries are kept and duplicates merge")
    expect(GardenMap.finished_from({"solved": ["9"]}, 10) == {9: true}, "index 9 is valid for 10 gardens")
    expect(GardenMap.finished_from({"solved": ["10"]}, 10) == {}, "index 10 is invalid for 10 gardens")
    expect(GardenMap.finished_from({"other": ["1"]}, 100) == {}, "missing solved key gives nothing")
    expect(GardenMap.finished_from({"solved": "5"}, 100) == {}, "solved that is not an array gives nothing")
    expect(GardenMap.finished_from([], 100) == {}, "raw array gives nothing")
    expect(GardenMap.finished_from("text", 100) == {}, "raw string gives nothing")
    expect(GardenMap.finished_from(null, 100) == {}, "raw null gives nothing")
    expect(GardenMap.finished_from(7, 100) == {}, "raw number gives nothing")

    # load_finished: a real file, a missing file and a broken file.
    _write_text(TEST_PATH, JSON.stringify({"solved": ["3", "40", "bad"]}))
    expect(GardenMap.load_finished(TEST_PATH, 100) == {3: true, 40: true},
        "load_finished reads the saved list")
    _write_text(TEST_PATH, "{\"solved\": [")
    expect(GardenMap.load_finished(TEST_PATH, 100) == {}, "broken JSON gives an empty list")
    _remove(TEST_PATH)
    expect(GardenMap.load_finished(TEST_PATH, 100) == {}, "missing file gives an empty list")

    _remove(TEST_PATH)
    print("garden map solved checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
