extends SceneTree
## Idea schedule for Shikaku Garden (QA checklist L5 and G6). An idea is a property of a
## board (LevelPlan.ideas_in). Board 1 uses the fewest ideas. Each board after it adds at
## most one idea not seen on an earlier board. Consecutive introductions are at most 12
## boards apart, and the last new idea comes at or after board N - 12. Every idea has a name.
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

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
    var ideas: Array = []
    for index in range(count):
        ideas.append(LevelPlan.ideas_in(Factory.make(index)))

    var fewest: bool = true
    for tags in ideas:
        if tags.size() < ideas[0].size():
            fewest = false
    expect(fewest, "board 1 has the fewest ideas (%d)" % ideas[0].size())

    for index in range(count):
        for tag in ideas[index]:
            expect(LevelPlan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [index + 1, tag])

    var seen: Dictionary = {}
    for tag in ideas[0]:
        seen[tag] = true
    var last_new: int = 1
    var schedule: PackedStringArray = PackedStringArray()
    for index in range(1, count):
        var fresh: Array = []
        for tag in ideas[index]:
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one new idea, got %s" % [index + 1, str(fresh)])
        if fresh.size() == 1:
            var gap: int = index + 1 - last_new
            expect(gap <= 12, "ideas arrive within 12 boards: board %d to %d" % [last_new, index + 1])
            seen[fresh[0]] = true
            schedule.append("%d:%s" % [index + 1, fresh[0]])
            last_new = index + 1

    expect(last_new >= count - 12, "the last new idea is at or after board %d (at %d)" % [count - 12, last_new])
    print("Shikaku idea schedule (board: new idea): " + ", ".join(schedule))
    print("Shikaku level plan: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
