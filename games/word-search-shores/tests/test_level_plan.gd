extends SceneTree
## Idea schedule (QA L5 and G6). Walks boards 1..COUNT in order:
##   (a) board 1 has the fewest idea tags of all boards;
##   (b) each board adds at most one idea not seen on an earlier board;
##   (c) consecutive boards that add an idea are at most MAX_GAP apart, and the
##       last new idea appears at or after board COUNT - MAX_GAP;
##   (d) every idea tag used has a name in LevelPlan.IDEA_NAMES, and every named
##       idea appears on some board.
## The schedule is printed as board -> new idea.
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
    var seen: Dictionary = {}
    var schedule: PackedStringArray = PackedStringArray()
    var counts: Array = []
    var previous_intro: int = 0
    var last_intro: int = 0
    var fewest: int = 1000000
    for index in range(count):
        var tags: Array = LevelPlan.ideas_in(Factory.make(index))
        counts.append(tags.size())
        fewest = mini(fewest, tags.size())
        var fresh: Array = []
        for tag in tags:
            expect(LevelPlan.IDEA_NAMES.has(tag), "board %d uses idea %s with no name" % [index + 1, tag])
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one new idea (adds %s)" % [index + 1, str(fresh)])
        if fresh.size() == 1:
            var number: int = index + 1
            expect(number - previous_intro <= MAX_GAP,
                "board %d follows the last new idea (board %d) by more than %d" % [number, previous_intro, MAX_GAP])
            previous_intro = number
            last_intro = number
            schedule.append("%d:%s" % [number, fresh[0]])
        for tag in tags:
            seen[tag] = true
    expect(int(counts[0]) == fewest, "board 1 has the fewest ideas (%d, fewest %d)" % [int(counts[0]), fewest])
    expect(last_intro >= count - MAX_GAP,
        "the last new idea is at board %d, at or after board %d" % [last_intro, count - MAX_GAP])
    expect(seen.size() == LevelPlan.IDEA_NAMES.size(),
        "%d ideas appear on boards, %d are named" % [seen.size(), LevelPlan.IDEA_NAMES.size()])
    print("Idea schedule (board:idea): " + ", ".join(schedule))
    print("Word Search Shores level plan: %d checks, %d failures, %d ideas, last new idea at board %d"
        % [checks, failures, seen.size(), last_intro])
    quit(0 if failures == 0 else 1)
