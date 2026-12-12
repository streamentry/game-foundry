extends SceneTree
const Garden = preload("res://scripts/garden_bed.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _luminance(color: Color) -> float:
    var lin: Array = []
    for c in [color.r, color.g, color.b]:
        lin.append(c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4))
    return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]


func _contrast(a: Color, b: Color) -> float:
    var la: float = _luminance(a)
    var lb: float = _luminance(b)
    return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _check_states() -> void:
    var fresh: Array = Garden.plot_states(0, 1, false, 120)
    expect(fresh.size() == 10, "fresh chapter has ten plots")
    expect(fresh[0] == Garden.CURRENT, "fresh first plot is current")
    var fresh_rest_future := true
    for i in range(1, 10):
        if fresh[i] != Garden.FUTURE:
            fresh_rest_future = false
    expect(fresh_rest_future, "fresh remaining plots are future")

    var mid: Array = Garden.plot_states(3, 4, false, 120)
    expect(mid[0] == Garden.SOLVED and mid[1] == Garden.SOLVED and mid[2] == Garden.SOLVED, "first three boards solved")
    expect(mid[3] == Garden.CURRENT, "board index 3 is current")
    expect(mid[4] == Garden.FUTURE, "board after current is future")

    var solved_now: Array = Garden.plot_states(3, 5, true, 120)
    expect(solved_now[3] == Garden.SOLVED, "solved_now makes current board solved")
    expect(Garden.bloom_count(solved_now) == 4, "four blooms after solving board 4")

    var replay: Array = Garden.plot_states(2, 8, false, 120)
    var replay_ok := true
    for i in range(0, 7):
        if replay[i] != Garden.SOLVED:
            replay_ok = false
    expect(replay_ok and replay[2] == Garden.SOLVED, "replay of board 2 keeps plots 0..6 solved")
    expect(replay[7] == Garden.FUTURE, "plot 7 stays future on replay")

    var chapter_two: Array = Garden.plot_states(15, 16, false, 120)
    expect(chapter_two.size() == 10, "chapter two has ten plots")
    expect(Garden.bloom_count(chapter_two) == 5, "chapter two has five solved plots")
    expect(chapter_two[5] == Garden.CURRENT, "board 15 (0-based index 15) is relative plot 5 in chapter two")

    var last: Array = Garden.plot_states(119, 120, true, 120)
    expect(last.size() == 10 and Garden.bloom_count(last) == 10, "last chapter fully bloomed")

    expect(Garden.bloom_count([]) == 0, "empty bloom count is zero")
    expect(Garden.bloom_count([Garden.SOLVED, Garden.CURRENT, Garden.FUTURE]) == 1, "bloom count counts only solved")


func _check_contrast() -> void:
    var bg := Color("#2A6446")
    expect(_contrast(Color("#CBE2CC"), bg) >= 3.0, "leaf and seed ink contrast against bg is at least 3:1")
    expect(_contrast(Color("#E9B449"), bg) >= 3.0, "gold petal contrast against bg is at least 3:1")


func _check_scene() -> void:
    var bed = Garden.new()
    get_root().add_child(bed)
    bed.size = Vector2(382, 64)
    await process_frame

    bed.set_board(3, 4, false, 120, false)
    expect(String(bed.accessibility_name).contains("3 of 10"), "accessibility name reports 3 of 10 in bloom")
    expect(bed.running() == 0, "no animation without animate_new")

    bed.set_board(3, 5, true, 120, true)
    expect(bed.running() == 1, "grow tween running after a new bloom")
    expect(bed._grow.has(3), "newly solved plot is tracked as growing")
    await create_timer(0.7).timeout
    expect(bed.running() == 0, "grow tween finished after 0.7 s")
    expect(bed._grow.is_empty(), "grow progress cleared after finish")

    bed.reduced_motion = true
    bed.set_board(4, 6, true, 120, true)
    expect(bed.running() == 0, "reduced motion draws new bloom instantly")
    expect(bed._grow.is_empty(), "reduced motion leaves no grow progress")
    expect(String(bed.accessibility_name).contains("5 of 10"), "accessibility name reports 5 of 10 after reduced-motion solve")

    bed.queue_free()
    await process_frame


func _initialize() -> void:
    _check_states()
    _check_contrast()
    await _check_scene()
    print("GardenBed: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
