extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const ClueMarks = preload("res://scripts/clue_marks.gd")
var count: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var first: Dictionary = Factory.make(0)
    var blank: Array = Rules.blank(first)
    for cell in range(Rules.cell_count(first)):
        var clue: int = int(first["clues"][cell])
        var mark: String = ClueMarks.state(first, blank, cell)
        if clue < 0:
            expect(mark == "none", "board 0 cell %d without clue is none" % cell)
        elif clue == 0:
            expect(mark == "done", "board 0 cell %d clue 0 with no sides is done" % cell)
        else:
            expect(mark == "open", "board 0 cell %d clue %d with no sides is open" % [cell, clue])

    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var entries: Array = Rules.blank(board)
        for id in Factory.reference_edges(index):
            entries[int(id)] = 1
        for cell in range(Rules.cell_count(board)):
            if int(board["clues"][cell]) < 0:
                continue
            expect(ClueMarks.state(board, entries, cell) == "done",
                "board %d cell %d reference loop reads done" % [index, cell])

    var target: int = -1
    var target_clue: int = -1
    for cell in range(Rules.cell_count(first)):
        var clue: int = int(first["clues"][cell])
        if clue >= 0 and clue < 4:
            target = cell
            target_clue = clue
            break
    expect(target >= 0, "board 0 has a clue below 4 for the hand case")
    if target >= 0:
        var all_four: Array = Rules.blank(first)
        for edge in Rules.cell_edges(first, target):
            all_four[int(edge)] = 1
        expect(ClueMarks.state(first, all_four, target) == "over",
            "cell with clue %d and four sides drawn is over" % target_clue)
        var exact: Array = Rules.blank(first)
        var edges: Array = Rules.cell_edges(first, target)
        for i in range(target_clue):
            exact[int(edges[i])] = 1
        expect(ClueMarks.state(first, exact, target) == "done",
            "cell with clue %d and exactly %d sides drawn is done" % [target_clue, target_clue])

    print("clue_marks checks=%d failures=%d" % [count, failures])
    quit(1 if failures > 0 else 0)
