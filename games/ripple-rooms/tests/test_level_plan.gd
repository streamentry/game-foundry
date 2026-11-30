extends SceneTree
## Level plan (DESIGN.md § Level plan, QA L5 and G6): one new idea per board at most, a new
## idea at least every 12 boards, the last idea within the last 12 boards, and every idea has a
## name. Each new idea also appears on the next two boards. Prints the idea schedule.
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const MAX_GAP: int = 12
const REUSE_BOARDS: int = 2

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var count: int = Factory.COUNT
    var tags_by_board: Array = []
    var seen: Dictionary = {}
    var intro: Array = []  # [board number, idea tag] for each board that adds an idea
    for index in range(count):
        var number: int = index + 1
        var tags: Array = LevelPlan.ideas_in(Factory.make(index))
        tags_by_board.append(tags)
        var new_tags: Array = []
        for tag in tags:
            expect(LevelPlan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [number, tag])
            if not seen.has(tag):
                new_tags.append(tag)
        expect(new_tags.size() <= 1, "board %d adds at most one idea (adds %s)" % [number, str(new_tags)])
        if new_tags.size() == 1:
            intro.append([number, new_tags[0]])
        for tag in tags:
            seen[tag] = true

    # (a) board 1 has the fewest ideas (ties allowed).
    var first_count: int = tags_by_board[0].size()
    for index in range(1, count):
        expect(first_count <= tags_by_board[index].size(),
            "board 1 has the fewest ideas (board %d has %d, board 1 has %d)"
            % [index + 1, tags_by_board[index].size(), first_count])

    # (c) new ideas keep arriving: the first within 12 boards, gaps of at most 12, and the last
    # one in the last 12 boards.
    expect(not intro.is_empty() and int(intro[0][0]) - 1 <= MAX_GAP,
        "the first new idea appears within %d boards of board 1" % MAX_GAP)
    # H4: the first new idea is on board 2 or 3, so a new player meets it at once.
    expect(not intro.is_empty() and (int(intro[0][0]) == 2 or int(intro[0][0]) == 3),
        "the first new idea is on board 2 or 3 (it is on board %s)" % str(intro[0][0] if not intro.is_empty() else "none"))
    for i in range(1, intro.size()):
        var gap: int = int(intro[i][0]) - int(intro[i - 1][0])
        expect(gap <= MAX_GAP, "idea %s (board %d) follows %s by %d boards (max %d)"
            % [intro[i][1], intro[i][0], intro[i - 1][1], gap, MAX_GAP])
    expect(not intro.is_empty() and int(intro[-1][0]) >= count - MAX_GAP,
        "the last new idea appears at or after board %d" % (count - MAX_GAP))

    # Each new idea is reused on the next boards (test), before it is mixed in.
    for entry in intro:
        var number: int = int(entry[0])
        for follow in range(number + 1, mini(number + REUSE_BOARDS, count) + 1):
            expect(tags_by_board[follow - 1].has(entry[1]),
                "idea %s from board %d is reused on board %d" % [entry[1], number, follow])

    print("Idea schedule (board: new idea):")
    var lines: PackedStringArray = PackedStringArray()
    for entry in intro:
        lines.append("%d: %s" % [entry[0], entry[1]])
    print("  " + ", ".join(lines))
    print("Level plan: %d boards, %d ideas, %d checks, %d failures" % [count, intro.size(), checks, failures])
    quit(0 if failures == 0 else 1)
