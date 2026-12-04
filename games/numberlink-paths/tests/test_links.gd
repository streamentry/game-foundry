extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    call_deferred("_run")

## Independent oracle: every unordered pair of adjacent squares with the same non-zero value.
func _brute_links(n: int, entries: Array) -> Array:
    var out: Array = []
    for i in range(entries.size()):
        for j in range(i + 1, entries.size()):
            var distance: int = absi(i / n - j / n) + absi(i % n - j % n)
            if distance == 1 and int(entries[i]) != 0 and int(entries[i]) == int(entries[j]):
                out.append([i, j, int(entries[i])])
    return out

func _check_shape(level: Dictionary, entries: Array, note: String) -> void:
    var n: int = Rules.side(level)
    var found: Array = Rules.links(level, entries)
    var expected: Array = _brute_links(n, entries)
    expect(found.size() == expected.size(), "%s: link count matches brute force (%d vs %d)" % [note, found.size(), expected.size()])
    for link in found:
        expect(int(link[0]) < int(link[1]), "%s: link is ordered a < b" % note)
        expect(int(link[2]) > 0, "%s: link colour is positive" % note)
        expect(int(entries[int(link[0])]) == int(entries[int(link[1])]), "%s: link joins one value only" % note)
        expect(int(entries[int(link[0])]) == int(link[2]), "%s: link colour matches its squares" % note)

func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

    # Pure checks on a hand-made 3x3 board.
    var small: Dictionary = {"size": 3, "endpoints": [[0, 1], [8, 1]]}
    var small_entries: Array = [1, 1, 2,
        0, 2, 2,
        3, 0, 3]
    _check_shape(small, small_entries, "3x3 hand-made")
    expect(Rules.links(small, small_entries).size() == 3, "3x3 hand-made has three adjacent same-pen pairs")
    expect(Rules.links(small, [1, 2, 1, 0, 0, 0, 0, 0, 0]).is_empty(), "different neighbours do not link")
    expect(Rules.links(small, [0, 0, 0, 0, 0, 0, 0, 0]).is_empty(), "blank 3x3 has no links")
    expect(Rules.links(small, [1, 1]).is_empty(), "wrong-length entries give no links")

    var level: Dictionary = Factory.make(0)
    var n: int = Rules.side(level)
    var blank: Array = Rules.blank(level)
    _check_shape(level, blank, "board 0 blank")
    expect(Rules.links(level, blank).is_empty(), "blank board has no links")

    var answer: Array = Factory.reference_solution(0)
    _check_shape(level, answer, "board 0 reference")
    expect(Rules.links(level, answer).size() > 0, "reference solution has links")

    var half: Array = answer.duplicate()
    for p in range(half.size()):
        if int(blank[p]) == 0 and p % 3 == 0:
            half[p] = 0
    _check_shape(level, half, "board 0 half-painted")
    expect(Rules.links(level, half).size() < Rules.links(level, answer).size(), "clearing squares removes links")

    # Scene: painting pen 1 draws its joining bars.
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads as a project")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["level"] == 0, "first puzzle launches")
    for p in range(answer.size()):
        if int(blank[p]) == 0 and int(answer[p]) == 1:
            app.pen = 1
            app._paint(p)
    await process_frame
    await process_frame
    var expected_links: int = Rules.links(app.level, app.state["entries"]).size()
    expect(expected_links > 0, "painted pen 1 forms at least one link on the board")
    expect(app.links_drawn == expected_links, "scene draws one bar per link (%d vs %d)" % [app.links_drawn, expected_links])

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Links: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
