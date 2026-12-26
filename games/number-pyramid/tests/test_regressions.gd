extends SceneTree
## Faults found by the independent review of 1.1.0 and in captures, each with the steps that showed it.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const Progress = preload("res://scripts/progress.gd")
const BigFactory = preload("res://scripts/big_factory.gd")
const BigProgress = preload("res://scripts/big_progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _clean() -> void:
    for file in DirAccess.get_files_at("user://"):
        DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func _press(key: Key, code: int = 0) -> void:
    for down in [true, false]:
        var event := InputEventKey.new()
        event.keycode = key
        event.physical_keycode = key
        event.unicode = code
        event.pressed = down
        root.push_input(event)
        await process_frame


func _solve(app: Node) -> void:
    var answer: Array = Factory.reference_solution(int(app.state["level"]))
    for i in range(4):
        app._set_entry(i, int(answer[i]))


func _run() -> void:
    _clean()
    root.size = Vector2i(414, 896)
    root.content_scale_size = root.size
    var app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    app.set_reduced_motion(true)
    app.set_language("en")
    app.menu.close()
    await process_frame
    await _solved_stays(app)
    await _keys(app)
    await _focus(app)
    await _kept_stones(app)
    await _copy(app)
    await _midnight(app)
    await _language(app)
    app.Look.clear_pages(app)
    app.queue_free()
    await process_frame
    _old_save()
    _hints_decide()
    _clean()
    print("regressions checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _solved_stays(app: Node) -> void:
    app._pick_big(0)
    var answer: Array = BigFactory.reference_solution(0)
    for i in range(answer.size()):
        if not app.big._clues.has(i):
            app.big.select(i)
            for digit in str(int(answer[i])):
                app.big.type_digit(int(digit))
    app.big.undo()
    expect(BigProgress.is_solved(BigProgress.load_saved(), 0), "Undo after a win keeps the big pyramid solved")
    app.big.restart()
    expect(BigProgress.is_solved(BigProgress.load_saved(), 0), "Restart keeps the big pyramid solved")
    var stones: int = app.big.entries.count(0)
    app.big.undo()
    expect(app.big.entries.count(0) < stones, "Undo brings back a restarted big pyramid")
    app.big.close()
    app._set_entry(app.selected, 7)
    var journey: Array = app.state["entries"].duplicate()
    app._restart()
    app._undo()
    expect(app.state["entries"] == journey, "Undo brings back a restarted journey pyramid")
    app._restart()
    await process_frame


func _keys(app: Node) -> void:
    app._pick_big(3)
    app._open_map()
    var entries: Array = app.big.entries.duplicate()
    await _press(KEY_7, 55)
    expect(app.big.entries == entries, "a digit does not reach the pyramid under the map")
    await _press(KEY_ESCAPE)
    expect(not app.quarry_map.visible and app.big.visible, "Escape closes the map, not the pyramid under it")
    app._open_help("big")
    await _press(KEY_7, 55)
    expect(app.big.entries == entries, "a digit does not reach the pyramid under the help")
    await _press(KEY_ESCAPE)
    expect(not app.help.visible and app.big.visible, "Escape closes the help only")
    await _press(KEY_7, 55)
    expect(app.big.entries != entries, "with nothing on top a digit is written")
    app.big.restart()
    app.big.close()


func _focus(app: Node) -> void:
    app._pick_big(0)
    await _tabs(app, app.big, "a big pyramid")
    app._open_help("big")
    await _tabs(app, app.help, "the help")
    app.help.close()
    app.big.close()
    app._open_menu()
    await _tabs(app, app.menu, "the Menu")
    app.menu.close()
    app._open_map()
    await _tabs(app, app.quarry_map, "the map")
    app.quarry_map.close()
    await process_frame
    expect(app.map_button.has_focus(), "the board can take focus again")


func _tabs(_app: Node, page: Node, what: String) -> void:
    var outside := 0
    for i in 60:
        await _press(KEY_TAB)
        var at := root.gui_get_focus_owner()
        outside += 1 if at != null and at != page and not page.is_ancestor_of(at) else 0
    expect(outside == 0, "Tab stays inside %s (%d of 60 outside)" % [what, outside])


func _kept_stones(app: Node) -> void:
    for i in 3:
        _solve(app)
        app._onward()
    app._set_entry(app.selected, 4)
    var kept: Array = app.state["entries"].duplicate()
    app._pick_journey(0)
    expect(app.state["entries"] == Rules.blank(app.level), "a solved pyramid opens fresh, to be played again")
    app._pick_journey(3)
    expect(app.state["entries"] == kept, "a pyramid left half done keeps its stones")
    app._pick_journey(1)
    var saved: Dictionary = Progress.load_saved()
    expect(saved["parked"]["3"] == kept, "the kept stones are in the save file")
    app._enter_daily()
    expect(not app.state.has("parked"), "today's board carries no journey stones")
    expect(app.state["entries"] == Rules.blank(app.level), "today's board starts empty")
    expect(not app.see_map_button.visible, "today's board is not in the quarry")
    _solve(app)
    expect(not app.see_map_button.visible, "also after a win on today's board")
    app._leave_daily()
    app._pick_journey(3)
    expect(app.state["entries"] == kept, "today's board does not lose the kept stones")
    app._pick_journey(0)
    await process_frame


func _copy(app: Node) -> void:
    app._open_menu()
    app.menu.copy_button.pressed.emit()
    expect(app.menu.copy_button.text.begins_with("Challenge copied"), "the button says that the challenge was copied")
    app.menu.close()
    app._open_menu()
    expect(app.menu.copy_button.text == "Copy challenge", "and is itself again the next time")
    app.menu.close()
    await process_frame


## A board begun on one day and finished after midnight belongs to the day it was begun.
func _midnight(app: Node) -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    app._enter_daily()
    app.daily_date = "2026-01-05"
    _solve(app)
    expect(Daily.is_solved("2026-01-05") and not Daily.is_solved(Daily.today()), "the win counts for the day the board was begun")
    app._leave_daily()
    await process_frame


func _language(app: Node) -> void:
    app._pick_journey(3)
    for i in range(4):
        app._select(i)
    _solve(app)
    app.solve_note = "note"
    app._refresh()
    app.set_language("de")
    app.menu.close()
    expect(app.solve_note == "note" and app.plaque.visible, "a finished board keeps its line through a change of language")
    app.set_language("en")
    app.menu.close()
    await process_frame


## A save written by 1.0.2, byte for byte in its form.
func _old_save() -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    var stones: Array = Rules.blank(Factory.make(41))
    file.store_string(JSON.stringify({"version": 1, "level": 41, "unlocked": 58, "entries": stones}))
    file.close()
    var state: Dictionary = Progress.load_saved()
    expect(int(state["level"]) == 41 and int(state["unlocked"]) == 58 and state["entries"] == stones, "a save from 1.0.2 loads as it was")
    var odd: Dictionary = {"version": 1, "level": 41, "unlocked": 58, "entries": stones,
        "parked": {"3": [1, 2], "x": [1, 2, 3, 4], "57": Rules.blank(Factory.make(57)), "58": Rules.blank(Factory.make(58)), "-1": [], "4": "no"}}
    var kept: Dictionary = Progress.validated(odd)
    expect(kept["parked"].keys() == ["57"], "damaged kept stones are dropped and the rest of the save stays")


## The lit clues, with the stones already there, leave exactly one number for the stone in question.
func _hints_decide() -> void:
    var most := 0
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var answer: Array = Factory.reference_solution(index)
        var entries: Array = Rules.blank(level)
        while entries.has(0):
            var hint: Dictionary = Hints.next_hint(level, entries, answer)
            var stone: int = hint["cells"][0]
            var lit: Array = hint["area"].filter(func(p: Variant) -> bool: return int(p) >= 4)
            most = maxi(most, lit.size())
            var numbers := {}
            var open: Array = range(4).filter(func(i: int) -> bool: return int(entries[i]) == 0)
            for code in range(int(pow(9, open.size()))):
                var trial: Array = entries.duplicate()
                var rest: int = code
                for i in open:
                    trial[i] = rest % 9 + 1
                    rest /= 9
                var all: Array = Rules.values(trial)
                if lit.all(func(p: Variant) -> bool: return int(all[int(p)]) == int(Rules.clues(level)[int(p)])):
                    numbers[trial[stone]] = true
            expect(numbers.keys() == [int(answer[stone])], "board %d: the lit clues settle bottom stone %d" % [index + 1, stone + 1])
            entries[stone] = int(answer[stone])
            if index % 8 != 0:
                break   # the first hint of every board, every hint of each eighth board
    print("most clues lit for one hint: %d" % most)
