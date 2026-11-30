extends SceneTree
## Idea schedule (L5 introduce, test, combine; G6 ideas keep arriving). Walks boards 1..COUNT
## in order and checks the tags computed from each board's data by level_plan.gd.
## (a) board 1 has the fewest idea tags, (b) each board adds at most one tag not seen before,
## (c) new ideas arrive at most 12 boards apart, the first on board 2 or 3 (QA H4), and the
## last one at or after board COUNT - 12, (d) every tag has a name in IDEA_NAMES.
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const MAX_GAP: int = 12

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var count: int = Factory.COUNT
    var tags_per_board: Array = []
    for i in range(count):
        tags_per_board.append(LevelPlan.ideas_in(Factory.make(i)))

    var first_tags: int = (tags_per_board[0] as Array).size()
    var fewest: bool = true
    for tags in tags_per_board:
        if (tags as Array).size() < first_tags:
            fewest = false
    expect(fewest, "board 1 has the fewest idea tags (%d)" % first_tags)

    var seen: Dictionary = {}
    var introductions: Array = []
    for i in range(count):
        var new_tags: Array = []
        for tag in tags_per_board[i]:
            if not seen.has(tag):
                new_tags.append(tag)
                seen[tag] = true
        expect(new_tags.size() <= 1, "board %d adds at most one new idea (%s)" % [i + 1, str(new_tags)])
        if new_tags.size() == 1:
            introductions.append([i + 1, new_tags[0]])

    print("Idea schedule (board -> new idea):")
    for entry in introductions:
        print("  board %3d  %-12s %s" % [entry[0], entry[1], LevelPlan.IDEA_NAMES.get(entry[1], "?")])

    expect(introductions.size() > 0, "some idea is introduced")
    if introductions.size() > 0:
        expect(int(introductions[0][0]) <= MAX_GAP, "the first new idea arrives by board %d" % MAX_GAP)
        # H4: the first new idea comes on board 2 or 3, right after the plain opening board.
        expect(int(introductions[0][0]) in [2, 3],
            "the first new idea arrives on board 2 or 3 (board %d)" % introductions[0][0])
        for k in range(1, introductions.size()):
            var gap: int = int(introductions[k][0]) - int(introductions[k - 1][0])
            expect(gap <= MAX_GAP, "gap before board %d is %d (max %d)" % [introductions[k][0], gap, MAX_GAP])
        var last: int = int(introductions[introductions.size() - 1][0])
        expect(last >= count - MAX_GAP, "the last new idea (board %d) arrives at or after board %d" % [last, count - MAX_GAP])
    print("Ideas introduced: %d; last at board %s" % [introductions.size(),
        str(introductions[introductions.size() - 1][0]) if introductions.size() > 0 else "-"])

    for tag in seen:
        expect(LevelPlan.IDEA_NAMES.has(tag), "idea %s has a name" % tag)

    print("Level plan: %d boards, %d checks, %d failures" % [count, checks, failures])
    quit(0 if failures == 0 else 1)
