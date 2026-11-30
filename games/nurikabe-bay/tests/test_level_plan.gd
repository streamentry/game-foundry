extends SceneTree
## Level plan (L5 and G6): boards arrive in order, board 1 has the fewest ideas, each board
## adds at most one idea not seen before, a new idea arrives at least every 12 boards, the
## last one at or after board N - 12, and every idea has a name. Prints the idea schedule and
## how many arrivals are used again on one of the next two boards (a preference, not a check).
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")
const MAX_GAP := 12

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _initialize() -> void:
    var watchdog := create_timer(240.0)
    watchdog.timeout.connect(func() -> void:
        push_error("level plan watchdog")
        quit(1))
    var total: int = Factory.COUNT
    var tags_by_board: Array = []
    var fewest: int = 1 << 30
    for index in range(total):
        var tags: Array = LevelPlan.ideas_in(Factory.make(index))
        expect(not tags.is_empty(), "board %d is decided by its techniques" % (index + 1))
        tags_by_board.append(tags)
        fewest = mini(fewest, tags.size())
    expect(tags_by_board[0].size() == fewest,
        "board 1 has the fewest ideas (%d, fewest %d)" % [tags_by_board[0].size(), fewest])
    expect(tags_by_board[0].size() == 1 and tags_by_board[0].has("core"),
        "board 1 uses only the core technique")

    var seen: Dictionary = {}
    var arrivals: Array = []  # [board number, idea]
    for index in range(total):
        var tags: Array = tags_by_board[index]
        var new_tags: Array = []
        for tag in tags:
            if not seen.has(tag):
                new_tags.append(tag)
        expect(new_tags.size() <= 1, "board %d adds at most one idea (%d new)" % [index + 1, new_tags.size()])
        if new_tags.size() == 1:
            arrivals.append([index + 1, new_tags[0]])
        for tag in tags:
            seen[tag] = true

    for tag in seen.keys():
        expect(LevelPlan.IDEA_NAMES.has(tag), "idea %s has a name" % tag)

    expect(not arrivals.is_empty() and int(arrivals[0][0]) <= MAX_GAP,
        "the first new idea arrives within %d boards" % MAX_GAP)
    # arrivals[0] is board 1 (core); the first idea after it must arrive on board 2 or 3 (H4).
    expect(arrivals.size() >= 2 and int(arrivals[1][0]) >= 2 and int(arrivals[1][0]) <= 3,
        "the first new idea after board 1 arrives on board 2 or 3 (H4)")
    for k in range(1, arrivals.size()):
        var gap: int = int(arrivals[k][0]) - int(arrivals[k - 1][0])
        expect(gap <= MAX_GAP, "idea %s arrives %d boards after the previous one" % [arrivals[k][1], gap])
    expect(not arrivals.is_empty() and int(arrivals.back()[0]) >= total - MAX_GAP,
        "the last new idea arrives at or after board %d" % (total - MAX_GAP))

    # Preference only: the idea comes back on one of the next two boards.
    var reused: int = 0
    for arrival in arrivals:
        var board: int = int(arrival[0])
        var tag: String = str(arrival[1])
        for later in [board + 1, board + 2]:
            if later <= total and tags_by_board[later - 1].has(tag):
                reused += 1
                break
    print("nurikabe-bay ideas used again within two boards: %d of %d" % [reused, arrivals.size()])

    var lines: PackedStringArray = []
    for arrival in arrivals:
        lines.append("%d:%s" % [int(arrival[0]), str(arrival[1])])
    print("nurikabe-bay idea schedule (board:idea): " + ", ".join(lines))
    print("nurikabe-bay level plan: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
