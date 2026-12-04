extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const LanternFill = preload("res://scripts/lantern_fill.gd")
const LoopBoard = preload("res://scripts/loop_board.gd")
var count: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var first: Dictionary = Factory.make(0)

    # (a) Hand-drawn shapes on the 3x3 board.
    var four_sides: Array = Rules.blank(first)
    for edge in Rules.cell_edges(first, 0):
        four_sides[int(edge)] = 1
    expect(LanternFill.inside_cells(first, four_sides) == [0],
        "the four sides of cell 0 enclose only cell 0")

    var border: Array = Rules.blank(first)
    var n: int = Rules.size_of(first)
    for col in range(n):
        border[int(Rules.cell_edges(first, col)[0])] = 1
        border[int(Rules.cell_edges(first, (n - 1) * n + col)[2])] = 1
    for row in range(n):
        border[int(Rules.cell_edges(first, row * n)[3])] = 1
        border[int(Rules.cell_edges(first, row * n + n - 1)[1])] = 1
    expect(LanternFill.inside_cells(first, border) == range(9),
        "the outer border encloses all nine cells")
    expect(LanternFill.inside_cells(first, Rules.blank(first)) == [],
        "blank entries enclose no cells")

    # (b) Every reference loop encloses cells, and each side is drawn exactly
    # when one of its adjacent squares (outside the grid counts as outside) is inside.
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var entries: Array = Rules.blank(board)
        for id in Factory.reference_edges(index):
            entries[int(id)] = 1
        var inside: Array = LanternFill.inside_cells(board, entries)
        expect(not inside.is_empty(), "board %d reference loop encloses cells" % index)
        var inside_set: Dictionary = {}
        for cell in inside:
            inside_set[cell] = true
        var adjacent: Array = []
        adjacent.resize(entries.size())
        for e in range(entries.size()):
            adjacent[e] = []
        for cell in range(Rules.cell_count(board)):
            for e in Rules.cell_edges(board, cell):
                adjacent[int(e)].append(cell)
        for e in range(entries.size()):
            var inside_neighbours: int = 0
            for cell in adjacent[e]:
                if inside_set.has(cell):
                    inside_neighbours += 1
            expect((int(entries[e]) == 1) == (inside_neighbours == 1),
                "board %d edge %d is drawn exactly when one neighbour is inside" % [index, e])

    # (c) Scene-free board: the glow follows the solved state.
    var solved: Array = Rules.blank(first)
    for id in Factory.reference_edges(0):
        solved[int(id)] = 1
    var board_view: LoopBoard = LoopBoard.new()
    root.add_child(board_view)
    await process_frame
    board_view.reduced_motion = true
    board_view.show_level(first, solved, 0)
    expect(board_view.glow_alpha == 1.0, "reduced motion shows the glow at once when solved")
    board_view.show_level(first, Rules.blank(first), 0)
    expect(board_view.glow_alpha == 0.0, "clearing the loop removes the glow")

    board_view.reduced_motion = false
    board_view.show_level(first, Rules.blank(first), 0)
    board_view.show_level(first, solved, 0)
    expect(board_view.glow_alpha == 0.0, "a fresh solve starts the fade from zero")
    board_view.queue_free()
    await process_frame

    print("lantern_fill checks=%d failures=%d" % [count, failures])
    quit(1 if failures > 0 else 0)
