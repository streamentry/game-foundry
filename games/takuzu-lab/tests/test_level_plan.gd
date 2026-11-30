extends SceneTree
## Idea schedule (DESIGN.md § Level plan). Walks boards 1..COUNT in order: board 1 has the
## fewest ideas; each board adds at most one idea not seen on an earlier board; a new idea
## arrives at least every MAX_GAP boards until the last one; the last new idea falls at or
## after board COUNT - MAX_GAP; every idea has a name; each new idea is used again on the
## next two boards. Prints the schedule.

const Factory = preload("res://scripts/puzzle_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const MAX_GAP := 12

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("level plan watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var count: int = Factory.COUNT
    expect(count == 120, "120 boards (got %d)" % count)

    var tags_by_board: Array = []
    for i in range(count):
        var level: Dictionary = Factory.make_level(i)
        expect(not level.is_empty(), "board %d loads" % (i + 1))
        tags_by_board.append([] if level.is_empty() else LevelPlan.ideas_in(level))

    # (a) board 1 has the fewest ideas.
    var fewest: int = 1 << 30
    for tags in tags_by_board:
        fewest = mini(fewest, tags.size())
    expect(tags_by_board[0].size() == fewest,
        "board 1 has the fewest ideas (%d, fewest is %d)" % [tags_by_board[0].size(), fewest])

    # (b) at most one new idea per board; (c) the gaps between introductions.
    var seen := {}
    var intro: Dictionary = {}
    var intro_boards: Array = []
    for i in range(count):
        var fresh: Array = []
        for tag in tags_by_board[i]:
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one idea (adds %s)" % [i + 1, str(fresh)])
        if fresh.size() == 1:
            intro[i + 1] = fresh[0]
            intro_boards.append(i + 1)
        for tag in tags_by_board[i]:
            seen[tag] = true

    var max_gap := 0
    for k in range(1, intro_boards.size()):
        max_gap = maxi(max_gap, int(intro_boards[k]) - int(intro_boards[k - 1]))
    expect(max_gap <= MAX_GAP, "new ideas at least every %d boards (largest gap %d)" % [MAX_GAP, max_gap])
    var last_intro: int = int(intro_boards.back()) if not intro_boards.is_empty() else 0
    expect(last_intro >= count - MAX_GAP,
        "the last new idea is at or after board %d (it is %d)" % [count - MAX_GAP, last_intro])

    # (d) every idea has a name; (e) each new idea is used again on the next two boards.
    for tags in tags_by_board:
        for tag in tags:
            expect(LevelPlan.IDEA_NAMES.has(tag), "idea %s has a name" % tag)
    for board in intro.keys():
        var tag: String = intro[board]
        for later in [int(board) + 1, int(board) + 2]:
            if later <= count:
                expect(tags_by_board[later - 1].has(tag),
                    "idea %s is used again on board %d" % [tag, later])

    print("idea schedule (board: new idea, description):")
    for board in intro_boards:
        print("  %3d  %-13s %s" % [board, intro[board], LevelPlan.IDEA_NAMES[intro[board]]])

    if failures == 0:
        print("PASS: level plan checks=%d failures=%d" % [checks, failures])
        quit(0)
    else:
        print("FAIL: level plan checks=%d failures=%d" % [checks, failures])
        quit(1)
