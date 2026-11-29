extends SceneTree
## Idea schedule (LEVEL_ROUND_BRIEF L5, G6). Walks boards 1..COUNT in order and checks:
## (a) board 1 has the fewest idea tags, (b) each board adds at most one tag not seen on an
## earlier board, (c) consecutive introductions are at most 12 boards apart, starting from
## board 1, and the last introduction is at or after board COUNT - 12, (d) every tag has a
## name in Plan.IDEA_NAMES. Prints the schedule (board -> new tag).
const Factory = preload("res://scripts/level_factory.gd")
const Plan = preload("res://scripts/level_plan.gd")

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
    var tag_counts: Array = []
    var seen: Dictionary = {}
    var introductions: Array = []
    var listed: PackedStringArray = PackedStringArray()

    for index in range(count):
        var board: Dictionary = Factory.make(index)
        var number: int = index + 1
        var tags: Array = Plan.ideas_in(board)
        tag_counts.append(tags.size())
        var fresh: Array = []
        for tag in tags:
            expect(Plan.IDEA_NAMES.has(tag), "board %d tag %s has a name" % [number, tag])
            if not seen.has(tag):
                fresh.append(tag)
        expect(fresh.size() <= 1, "board %d adds at most one new tag (adds %d)" % [number, fresh.size()])
        for tag in fresh:
            seen[tag] = true
            introductions.append(number)
            listed.append("%d: %s" % [number, tag])

    var fewest: int = tag_counts.min()
    expect(int(tag_counts[0]) == fewest, "board 1 has the fewest idea tags (%d, fewest %d)" % [tag_counts[0], fewest])

    var previous: int = 1
    for number in introductions:
        expect(int(number) - previous <= MAX_GAP,
            "ideas arrive at most %d boards apart (gap to board %d is %d)" % [MAX_GAP, number, int(number) - previous])
        previous = int(number)
    expect(not introductions.is_empty(), "at least one idea is introduced")
    if not introductions.is_empty():
        expect(int(introductions.back()) >= count - MAX_GAP,
            "the last idea arrives at or after board %d (got %d)" % [count - MAX_GAP, introductions.back()])

    print("thermometer-studio idea schedule (board: new tag): " + ", ".join(listed))
    print("thermometer-studio idea plan: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
