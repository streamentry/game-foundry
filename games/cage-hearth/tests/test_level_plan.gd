extends SceneTree
## Idea schedule (QA checklist L5, G6). Walks boards 1..COUNT in order and checks:
## (a) board 1 has the fewest idea tags (ties allowed), (b) each board adds at most one
## tag not seen on an earlier board, (c) consecutive boards that add a new tag are at most
## 12 apart, and the last new idea is at or after board COUNT - 12, (d) every tag has a
## name in LevelPlan.IDEA_NAMES, and every named idea is used.
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const WINDOW: int = 12

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var total: int = Factory.COUNT
    var seen: Dictionary = {}
    var intro: Array = []
    var counts: Array = []
    for i in range(total):
        var board: Dictionary = Factory.make(i)
        var tags: Array = LevelPlan.ideas_in(board)
        counts.append(tags.size())
        var fresh: Array = []
        for tag in tags:
            expect(LevelPlan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [i + 1, tag])
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds %d new ideas (%s)" % [i + 1, fresh.size(), str(fresh)])
        for tag in fresh:
            seen[tag] = true
            intro.append([i + 1, tag])

    var fewest: bool = true
    for i in range(1, total):
        if counts[i] < counts[0]:
            fewest = false
    expect(fewest and counts[0] > 0, "board 1 has the fewest ideas (%d)" % counts[0])
    expect(intro.size() > 1 and int(intro[1][0]) <= 3,
        "the first new idea after board 1 is on board 2 or 3 (board %d)" % (int(intro[1][0]) if intro.size() > 1 else 0))

    var previous: int = 1
    for item in intro:
        var board: int = int(item[0])
        expect(board - previous <= WINDOW, "new idea %s at board %d is at most %d after board %d"
            % [str(item[1]), board, WINDOW, previous])
        previous = board
    var last_board: int = int(intro[intro.size() - 1][0])
    expect(last_board >= total - WINDOW, "last new idea (board %d) is at or after board %d"
        % [last_board, total - WINDOW])
    expect(seen.size() == LevelPlan.IDEA_NAMES.size(), "every named idea is used (%d of %d)"
        % [seen.size(), LevelPlan.IDEA_NAMES.size()])

    print("cage-hearth idea schedule (board: new idea):")
    var listed: PackedStringArray = PackedStringArray()
    for item in intro:
        listed.append("%d: %s" % [int(item[0]), str(item[1])])
    print("  " + ", ".join(listed))
    print("cage-hearth level plan: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
