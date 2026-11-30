extends SceneTree
## Idea schedule (QA L5, G6). Walks the boards in order and checks: board 1 has the fewest
## ideas; each board adds at most one idea not seen before; the gap between boards that add
## a new idea is at most 12 (counted from board 1); the last new idea is at or after
## COUNT - 12; every idea has a name. Prints the schedule.
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")
const MAX_GAP := 12

var count := 0
var errors := 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _initialize() -> void:
    var seen := {}
    var lines: Array = []
    var fewest := 1000000
    var board_one := -1
    var previous := 1
    var first_idea := -1
    var largest_gap := 0
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var tags: Array = LevelPlan.ideas_in(board)
        var number := index + 1
        if number == 1:
            board_one = tags.size()
        fewest = mini(fewest, tags.size())
        var fresh: Array = []
        for tag in tags:
            expect(LevelPlan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [number, tag])
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one new idea (%s)" % [number, str(fresh)])
        if fresh.size() == 1:
            if first_idea == -1:
                first_idea = number
            var gap := number - previous
            largest_gap = maxi(largest_gap, gap)
            expect(gap <= MAX_GAP, "a new idea within %d boards (board %d, previous %d)" % [MAX_GAP, number, previous])
            previous = number
            lines.append("  board %3d: %s" % [number, fresh[0]])
            seen[fresh[0]] = true
    expect(first_idea == 2 or first_idea == 3,
        "the first new idea is on board 2 or 3 (board %d)" % first_idea)
    expect(board_one == fewest, "board 1 has the fewest ideas (%d of fewest %d)" % [board_one, fewest])
    expect(previous >= Factory.COUNT - MAX_GAP,
        "the last new idea is at board %d, at or after %d" % [previous, Factory.COUNT - MAX_GAP])
    print("Idea schedule (%d boards, %d ideas):" % [Factory.COUNT, lines.size()])
    for line in lines:
        print(line)
    print("largest gap %d boards, last new idea at board %d" % [largest_gap, previous])
    print("Level plan: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
