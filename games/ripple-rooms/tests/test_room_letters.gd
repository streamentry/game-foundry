extends SceneTree
## Room letters follow reading order (design review fix): on boards 1 and 2 the room that
## holds the first square is A, each new room met row by row is the next letter, and the
## board shows the same letter in the same square the rules and hints use.
const DailyBoard = preload("res://scripts/daily_board.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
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


## Expected letter per room id, from a plain reading-order walk over the 16 squares.
func _expected_letters(board: Dictionary) -> Dictionary:
    var room_of: Array = []
    room_of.resize(16)
    for i in range(board["rooms"].size()):
        for p in board["rooms"][i]:
            room_of[int(p)] = i
    var letters: Dictionary = {}
    var next: int = 0
    for p in range(16):
        var room: int = int(room_of[p])
        if not letters.has(room):
            letters[room] = char(65 + next)
            next += 1
    return letters


func _check_pure(index: int) -> void:
    var board: Dictionary = Factory.make(index)
    var expected: Dictionary = _expected_letters(board)
    var label: String = "board %d" % (index + 1)
    expect(Rules.room_letter(board, _room_of(board, 0)) == "A", label + ": the room with the first square is A")
    for room in expected.keys():
        expect(Rules.room_letter(board, int(room)) == expected[room],
            "%s: room %d is %s in reading order" % [label, int(room), str(expected[room])])
    var seen: Array = []
    for p in range(16):
        var letter: String = Rules.room_letter(board, _room_of(board, p))
        if not seen.has(letter):
            seen.append(letter)
    var in_order: bool = true
    for rank in range(seen.size()):
        if seen[rank] != char(65 + rank):
            in_order = false
    expect(in_order, label + ": letters increase in reading order " + str(seen))


func _room_of(board: Dictionary, index: int) -> int:
    for i in range(board["rooms"].size()):
        if board["rooms"][i].has(index):
            return i
    return -1


func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    _check_pure(0)
    _check_pure(1)

    var scene: PackedScene = load("res://scenes/main.tscn")
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    for index in [0, 1]:
        Progress.set_level(app.state, index)
        app._load_level()
        await process_frame
        var board: Dictionary = Factory.make(index)
        var expected: Dictionary = _expected_letters(board)
        var heads: int = 0
        for p in range(16):
            var cell: Button = app.cells[p]
            var letter: Label = cell.get_node("RoomLetter") as Label
            var room: int = _room_of(board, p)
            var is_head: bool = int(board["rooms"][room].min()) == p
            if is_head:
                heads += 1
                expect(letter.visible and letter.text == expected[room],
                    "board %d: square %d shows room letter %s" % [index + 1, p, str(expected[room])])
                expect(letter.position.x >= 8.0 and letter.position.y >= 6.0,
                    "board %d: room letter is inset from the border" % (index + 1))
            else:
                expect(not letter.visible, "board %d: square %d has no letter" % [index + 1, p])
            expect(cell.accessibility_name.contains("room " + str(expected[room])),
                "board %d: square %d accessibility name names room %s" % [index + 1, p, str(expected[room])])
        expect(heads == board["rooms"].size(), "board %d: one letter per room" % (index + 1))
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("room letter checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
