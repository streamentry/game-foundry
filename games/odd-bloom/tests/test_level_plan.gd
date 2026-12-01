extends SceneTree
## Idea schedule of the journey (QA L5, G6). Each board adds at most one idea not seen on an
## earlier board, the gap between introductions is at most 12, the last idea arrives at or after
## board N - 12, and every idea has a plain name. Prints the schedule.

const Factory = preload("res://scripts/pattern_factory.gd")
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
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("level plan watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var seen: Dictionary = {}
    var last_new: int = 0
    var gaps: Array[int] = []
    var tag_counts: Array[int] = []
    print("idea schedule (board -> new idea):")
    for i in range(Factory.COUNT):
        var board_number: int = i + 1
        var tags: Array = LevelPlan.ideas_in(Factory.LEVELS[i])
        tag_counts.append(tags.size())
        var fresh: Array = []
        for tag in tags:
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one idea (%s)" % [board_number, ", ".join(fresh)])
        for tag in fresh:
            expect(LevelPlan.IDEA_NAMES.has(tag), "board %d: idea %s has a name" % [board_number, tag])
            print("  board %3d  %s" % [board_number, tag])
            if last_new > 0:
                gaps.append(board_number - last_new)
            last_new = board_number
            seen[tag] = true

    for i in range(1, Factory.COUNT):
        expect(tag_counts[0] <= tag_counts[i], "board 1 has the fewest ideas (board %d)" % (i + 1))
    for gap in gaps:
        expect(gap <= MAX_GAP, "ideas arrive at most %d boards apart (gap %d)" % [MAX_GAP, gap])
    expect(last_new >= Factory.COUNT - MAX_GAP,
        "the last idea arrives at or after board %d (board %d)" % [Factory.COUNT - MAX_GAP, last_new])
    expect(seen.size() == LevelPlan.IDEA_NAMES.size(),
        "every named idea is used (%d of %d)" % [seen.size(), LevelPlan.IDEA_NAMES.size()])
    print("ideas introduced: %d, boards: %d, largest gap: %d" % [
        seen.size(), Factory.COUNT, gaps.max() if not gaps.is_empty() else 0])
    print("Odd Bloom level plan: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
