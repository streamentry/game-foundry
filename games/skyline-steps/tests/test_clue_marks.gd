extends SceneTree
## Clue marks: matched clues show brackets, wrong full lines never do, names read plainly.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const ClueMarks = preload("res://scripts/clue_marks.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _check_pure()
    await _check_scene()
    print("clue marks: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_pure() -> void:
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var solved: Dictionary = ClueMarks.matched(level, Factory.reference_solution(i))
        var empty: Dictionary = ClueMarks.matched(level, Rules.blank(level))
        expect(solved.size() == 16 and empty.size() == 16, "board %d has 16 clue keys" % i)
        for edge in ClueMarks.EDGES:
            for index in range(4):
                var key: String = "%s%d" % [edge, index]
                var clue: int = ClueMarks.edge_clue(level, edge, index)
                expect(bool(solved[key]) == (clue > 0), "board %d solved %s matches clue %d" % [i, key, clue])
                expect(not bool(empty[key]), "board %d empty %s is not matched" % [i, key])

    # A full row that is wrong gets no mark on its own clues.
    var checked_wrong: bool = false
    for i in range(Factory.COUNT):
        if checked_wrong:
            break
        var level: Dictionary = Factory.make(i)
        var entries: Array = Factory.reference_solution(i).duplicate()
        for row in range(4):
            var clue: int = int(level["side"][2][row])
            if clue <= 0:
                continue
            var found: Array = []
            for a in range(1, 5):
                for b in range(1, 5):
                    for c in range(1, 5):
                        for d in range(1, 5):
                            var values: Array = [a, b, c, d]
                            if _distinct(values) and Rules.visible_heights(values) != clue:
                                found = values
                                break
                        if not found.is_empty():
                            break
                    if not found.is_empty():
                        break
                if not found.is_empty():
                    break
            for col in range(4):
                entries[row * 4 + col] = found[col]
            var marks: Dictionary = ClueMarks.matched(level, entries)
            expect(not bool(marks["left%d" % row]), "wrong full row %d gets no left mark" % row)
            checked_wrong = true
            break

    expect(checked_wrong, "found a board with a left clue to test a wrong row")

    expect(ClueMarks.clue_text(0, false) == "–", "blank clue keeps the en dash")
    expect(ClueMarks.clue_text(0, true) == "–", "blank clue stays a dash when matched")
    expect(ClueMarks.clue_text(3, false) == "3", "unmatched clue is plain digits")
    expect(ClueMarks.clue_text(3, true) == "[3]", "matched clue is bracketed")
    expect(ClueMarks.clue_text(4, true) == "[4]", "four fits the bracket shape")

    var named: String = ClueMarks.clue_name("top", 1, 3, true)
    expect(named.contains("3 buildings") and named.contains("column 2") and named.contains("top"),
        "matched clue name gives count, edge and column: %s" % named)
    expect(named.contains("matched") and not named.contains("not matched"),
        "matched clue name says matched: %s" % named)
    var waiting: String = ClueMarks.clue_name("left", 0, 2, false)
    expect(waiting.contains("not matched yet") and waiting.contains("row 1"),
        "unmatched clue name says not matched yet: %s" % waiting)
    expect(ClueMarks.clue_name("right", 3, 1, true).contains("1 building"), "singular building in name")
    var blank: String = ClueMarks.clue_name("bottom", 1, 0, false)
    expect(blank.begins_with("No clue") and blank.contains("bottom") and blank.contains("column 2"),
        "blank clue name: %s" % blank)


func _distinct(values: Array) -> bool:
    var seen: Dictionary = {}
    for v in values:
        if seen.has(v):
            return false
        seen[v] = true
    return true


func _check_scene() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads for clue marks")
    if source == null:
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.clue_labels.size() == 16, "scene keeps 16 edge clue labels")
    for key in app.clue_labels:
        expect(not str(app.clue_labels[key].text).contains("["), "no clue marked on an empty board: %s" % key)
    var answer: Array = Factory.reference_solution(0)
    for i in range(16):
        if int(Rules.blank(app.level)[i]) == 0:
            app._select(i)
            app._enter(int(answer[i]))
    expect(Rules.complete(app.level, app.state["entries"]), "scene board 1 solved by real input")
    var marks: Dictionary = ClueMarks.matched(app.level, app.state["entries"])
    for key in app.clue_labels:
        var text: String = str(app.clue_labels[key].text)
        expect(text.contains("[") == bool(marks[key]), "scene clue %s bracket matches mark" % key)
        expect(app.clue_labels[key].accessibility_name != "", "scene clue %s has a spoken name" % key)
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
