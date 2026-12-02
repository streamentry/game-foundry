extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")

var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

## Removes every user:// file this test or the scene can create, so runs stay isolated.
func _wipe() -> void:
    var paths: Array = [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.FILE_PATH + ".bak",
        "user://daily_board.json", "user://daily_board.json.tmp", "user://daily.json",
        "user://hints.json", "user://hints.json.tmp", "user://settings.json",
        "user://milestones.json"]
    for path in paths:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## The reference solution with every cell except the first free one left blank.
func _partial(index: int) -> Array:
    var level: Dictionary = Factory.make(index)
    var answer: Array = Factory.reference_solution(index)
    var entries: Array = Rules.blank(level)
    for i in range(entries.size()):
        if int(entries[i]) == 0:
            entries[i] = int(answer[i])
            break
    return entries

func _first_free(index: int) -> int:
    var blank: Array = Rules.blank(Factory.make(index))
    return blank.find(0)

func _old_format(level_index: int, entries: Array) -> Dictionary:
    return {"version": Progress.VERSION, "level": level_index, "unlocked": 2, "entries": entries}

func _pure_checks() -> void:
    # Old saves without "boards" still load unchanged.
    var partial: Array = _partial(2)
    var old: Dictionary = Progress.validated(_old_format(2, partial))
    expect(old["level"] == 2 and old["unlocked"] == 2, "old-format save keeps level and unlocked")
    expect(old["entries"] == partial, "old-format save keeps entries")
    expect(old.get("boards", null) == {}, "old-format save gains an empty boards map")

    # Previous then Next restores the half-finished board.
    var state: Dictionary = Progress.fresh()
    Progress.set_level(state, 0)
    var cell: int = _first_free(0)
    var answer0: Array = Factory.reference_solution(0)
    expect(Progress.update(state, cell, int(answer0[cell])), "board 0 accepts a correct entry")
    Progress.set_level(state, 1)
    expect(state["entries"] == Rules.blank(Factory.make(1)), "board 1 opens blank")
    Progress.set_level(state, 0)
    expect(int(state["entries"][cell]) == int(answer0[cell]), "board 0 restores its entry after a round trip")
    expect(Progress.remembered(state, 0), "board 0 is remembered while board 2 is open")

    # Blank boards leave no key behind.
    var clean: Dictionary = Progress.fresh()
    Progress.set_level(clean, 1)
    Progress.set_level(clean, 2)
    expect(not clean["boards"].has("0") and not clean["boards"].has("1"),
        "blank boards are not stored")
    expect(not Progress.remembered(clean, 0), "a blank board is not remembered")

    # remembered() reports board 0 after work, and only that board.
    var memo: Dictionary = Progress.fresh()
    Progress.set_level(memo, 0)
    Progress.update(memo, _first_free(0), int(answer0[_first_free(0)]))
    Progress.set_level(memo, 1)
    expect(Progress.remembered(memo, 0), "a board with work is remembered")
    expect(not Progress.remembered(memo, 1), "the open blank board is not remembered")

    # Invalid stored boards are dropped; the rest of the save survives.
    var good: Array = _partial(2)
    var given_overwritten: Array = Rules.blank(Factory.make(1))
    for id in Rules.givens(Factory.make(1)):
        given_overwritten[id] = 0
    var bad: Dictionary = {
        "version": Progress.VERSION, "level": 0, "unlocked": 3,
        "entries": Rules.blank(Factory.make(0)),
        "boards": {
            "2": good,
            "0": [1, 2, 3],
            "1": given_overwritten,
            "999": good,
            "abc": good,
            "3": "not an array",
            "5": Rules.blank(Factory.make(5)),
            "01": good,
        },
    }
    var cleaned: Dictionary = Progress.validated(bad)
    expect(cleaned["level"] == 0 and cleaned["unlocked"] == 3, "bad boards do not reset the save")
    expect(cleaned["boards"].keys() == ["2"], "only the valid stored board survives")
    expect(cleaned["boards"]["2"] == good, "the surviving board keeps its entries")
    var garbage: Dictionary = Progress.validated({"version": Progress.VERSION, "level": 0,
        "unlocked": 1, "entries": Rules.blank(Factory.make(0)), "boards": "oops"})
    expect(garbage["boards"] == {}, "non-dictionary boards become an empty map")

    # Save and load keep remembered boards.
    _wipe()
    var saved: Dictionary = Progress.fresh()
    saved["unlocked"] = 3
    Progress.set_level(saved, 1)
    Progress.update(saved, _first_free(1), int(Factory.reference_solution(1)[_first_free(1)]))
    Progress.set_level(saved, 2)
    expect(Progress.save(saved), "state with remembered boards is written")
    var loaded: Dictionary = Progress.load_saved()
    expect(loaded["boards"] == saved["boards"], "save and load keep the boards map")
    Progress.set_level(loaded, 1)
    expect(loaded["entries"][_first_free(1)] == int(Factory.reference_solution(1)[_first_free(1)]),
        "a loaded board restores its entry")
    _wipe()

func _scene_checks() -> void:
    _wipe()
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads for board memory")
    if source == null:
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    # Solve board 1 so Next unlocks, then place one entry on board 2.
    var answer0: Array = Factory.reference_solution(0)
    for i in range(answer0.size()):
        if int(Rules.blank(app.level)[i]) == 0:
            app._select(i)
            app._enter(int(answer0[i]))
    expect(Rules.complete(app.level, app.state["entries"]), "board 1 is solved in the scene")
    app._next()
    await process_frame
    expect(app.state["level"] == 1, "Next opens board 2")
    var cell: int = _first_free(1)
    var answer1: Array = Factory.reference_solution(1)
    app._select(cell)
    app._enter(int(answer1[cell]))
    expect(app.state["entries"][cell] == int(answer1[cell]), "board 2 takes the correct entry")
    app._previous()
    await process_frame
    expect(app.state["level"] == 0, "Previous returns to board 1")
    app._next()
    await process_frame
    expect(app.state["level"] == 1, "Next returns to board 2")
    expect(app.state["entries"][cell] == int(answer1[cell]), "board 2 keeps its entry after Previous and Next")

    # Today's board does not touch the journey; toggling back restores board 2.
    app._toggle_daily()
    await process_frame
    expect(app._in_daily(), "today's board opens")
    expect(app.state["entries"] == Rules.blank(app.level),
        "today's board starts blank, not with journey work")
    app._toggle_daily()
    await process_frame
    expect(not app._in_daily() and app.state["level"] == 1, "toggling back returns to journey board 2")
    expect(app.state["entries"][cell] == int(answer1[cell]), "journey board 2 keeps its entry after today's board")

    # Deterministic case: the journey board that shares today's index keeps its work,
    # and today's board must not show it.
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    app.state["unlocked"] = Factory.COUNT
    Progress.set_level(app.state, today_index)
    app._load_level()
    await process_frame
    var answer_today: Array = Factory.reference_solution(today_index)
    var today_cell: int = _first_free(today_index)
    app._select(today_cell)
    app._enter(int(answer_today[today_cell]))
    expect(app.state["entries"][today_cell] == int(answer_today[today_cell]),
        "journey board on today's index takes an entry")
    # First visit today: no saved daily board, so nothing can mask a copied journey board.
    DailyBoard.clear_all()
    app._toggle_daily()
    await process_frame
    expect(app._in_daily() and app.state["level"] == today_index, "today's board opens on its index")
    expect(app.state["entries"] == Rules.blank(app.level),
        "today's board ignores the journey work on the same index")
    app._toggle_daily()
    await process_frame
    expect(app.state["level"] == today_index and app.state["entries"][today_cell] == int(answer_today[today_cell]),
        "journey work on today's index survives a visit to today's board")

    app.queue_free()
    await process_frame
    _wipe()

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _wipe()
    _pure_checks()
    await _scene_checks()
    _wipe()
    print("Board memory: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
