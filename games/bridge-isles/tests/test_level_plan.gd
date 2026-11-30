extends SceneTree
## Idea schedule (QA checklist L5 and G6). Every board's idea tags come from its data
## (scripts/level_plan.gd ideas_in). Walking boards 1..COUNT in order:
## (a) board 1 has the fewest ideas, (b) each board adds at most one idea not seen on an
## earlier board, (c) the gap between boards that add a new idea is at most 12, the first
## comes by board 13, and the last new idea arrives at or after board COUNT - 12,
## (d) every idea has a name in IDEA_NAMES. The schedule is printed.
const Factory = preload("res://scripts/level_factory.gd")
const Plan = preload("res://scripts/level_plan.gd")
const MAX_GAP: int = 12

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _initialize() -> void:
    var total: int = Factory.COUNT
    var seen: Dictionary = {}
    var tags_per_board: Array = []
    var new_at: Array = []
    var lines: PackedStringArray = PackedStringArray()
    for index in range(total):
        var board: Dictionary = Factory.FIXTURES[index]
        var tags: Array = Plan.ideas_in(board)
        tags_per_board.append(tags.size())
        var fresh: Array = []
        for tag in tags:
            expect(Plan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [index + 1, tag])
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one new idea (adds %s)" % [index + 1, str(fresh)])
        if fresh.size() == 1:
            new_at.append([index + 1, fresh[0]])
            lines.append("%d %s" % [index + 1, fresh[0]])
        for tag in tags:
            seen[tag] = true

    var fewest: int = int(tags_per_board[0])
    for n in tags_per_board:
        if int(n) < fewest:
            fewest = int(n)
    expect(int(tags_per_board[0]) == fewest, "board 1 has the fewest ideas (%d)" % int(tags_per_board[0]))
    expect(Plan.ideas_in(Factory.FIXTURES[0]) == ["islands_5"], "board 1 uses only the core rule on five islands")

    expect(not new_at.is_empty() and int(new_at[0][0]) <= MAX_GAP + 1, "first new idea by board %d" % (MAX_GAP + 1))
    for i in range(1, new_at.size()):
        var gap: int = int(new_at[i][0]) - int(new_at[i - 1][0])
        expect(gap <= MAX_GAP, "gap of %d boards before board %d" % [gap, int(new_at[i][0])])
    var last: int = int(new_at[new_at.size() - 1][0])
    expect(last >= total - MAX_GAP, "last new idea at board %d, at or after %d" % [last, total - MAX_GAP])

    print("Idea schedule (board: new idea), %d introductions: %s" % [new_at.size(), ", ".join(lines)])
    print("bridge-isles level plan: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
