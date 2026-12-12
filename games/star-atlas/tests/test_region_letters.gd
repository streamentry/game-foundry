extends SceneTree
## Region letters follow reading order (design review fix): on boards 1 and 2 the region
## that holds the first square is A, each new region met row by row is the next letter, and
## the board, the hint text and the accessibility names all use that same letter.
const DailyBoard = preload("res://scripts/daily_board.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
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


## Expected letter per region id from a plain reading-order walk over the squares.
func _expected_letters(level: Dictionary) -> Dictionary:
    var letters: Dictionary = {}
    var next: int = 0
    for p in range(level["regions"].size()):
        var region: int = int(level["regions"][p])
        if not letters.has(region):
            letters[region] = char(65 + next)
            next += 1
    return letters


func _check_pure(index: int) -> void:
    var level: Dictionary = Factory.make(index)
    var expected: Dictionary = _expected_letters(level)
    var label: String = "board %d" % (index + 1)
    var first_region: int = int(level["regions"][0])
    expect(Rules.region_letter(level, first_region) == "A", label + ": the region with the first square is A")
    for region in expected.keys():
        expect(Rules.region_letter(level, int(region)) == expected[region],
            "%s: region %d is %s in reading order" % [label, int(region), str(expected[region])])
    var entries: Array = Rules.blank(level)
    var hint: Dictionary = Hints.next_hint(level, entries, Factory.reference_stars(index))
    expect(hint["kind"] == "reveal", label + ": first hint is a region hint")
    var hinted_region: int = int(level["regions"][int(hint["area"][0])])
    var letter: String = expected[hinted_region]
    expect(String(hint["text"]).begins_with("Look at region %s:" % letter),
        label + ": hint names region %s" % letter)
    expect(String(hint["reveal_text"]).begins_with("Region %s's star" % letter),
        label + ": reveal names region %s" % letter)


func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    _check_pure(0)
    _check_pure(1)

    var packed: PackedScene = load("res://scenes/main.tscn")
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    for index in [0, 1]:
        Progress.set_level(app.state, index)
        app._load_level()
        await process_frame
        var level: Dictionary = Factory.make(index)
        var expected: Dictionary = _expected_letters(level)
        var n: int = int(level["size"])
        var heads: int = 0
        for p in range(n * n):
            var cell: Button = app.cells[p]
            var region: int = int(level["regions"][p])
            var letters: Array = []
            for child in cell.get_children():
                if child is Label:
                    letters.append(child)
            var is_head: bool = int(level["regions"].find(region)) == p
            if is_head:
                heads += 1
                expect(letters.size() == 1 and (letters[0] as Label).text == expected[region],
                    "board %d: square %d shows region letter %s" % [index + 1, p, str(expected[region])])
            else:
                expect(letters.is_empty(), "board %d: square %d has no region letter" % [index + 1, p])
            expect(cell.accessibility_name.contains("region " + str(expected[region])),
                "board %d: square %d accessibility name names region %s" % [index + 1, p, str(expected[region])])
        expect(heads == expected.size(), "board %d: one letter per region" % (index + 1))
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("region letter checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
