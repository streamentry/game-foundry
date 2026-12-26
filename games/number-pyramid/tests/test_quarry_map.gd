extends SceneTree
## Quarry map: 200 journey stones and 60 big pyramid stones, pyramid order, states, picks, fit and scroll.
const QuarryMap = preload("res://scripts/quarry_map.gd")
const Display = preload("res://scripts/display.gd")
const Look = preload("res://scripts/look.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _frames(count: int) -> void:
    for i in count:
        await process_frame


func _run() -> void:
    # Arvo and the default font have no check mark; it relies on the platform's system fallback, which headless cannot show.
    print("NOTE check mark in title font=%s, default font=%s" % [str(Look.TITLE_FONT.has_char(0x2713)), str(ThemeDB.fallback_font.has_char(0x2713))])
    for size in SIZES:
        for large in [false, true]:
            await _case(size, large)
    Display.set_large_text(false)
    print("quarry map checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _case(size: Vector2i, large: bool) -> void:
    root.size = size
    root.content_scale_size = size
    Display.set_large_text(large)
    var host := Control.new()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(host)
    Display.watch(host)
    var map = QuarryMap.attach(host)
    var tag := "%s large=%s" % [str(size), str(large)]
    var t0 := Time.get_ticks_msec()
    map.open(_info(0, 1, false, "journey"))
    var journey_ms := Time.get_ticks_msec() - t0
    print("%s first journey open ms=%d" % [tag, journey_ms])
    expect(journey_ms < 1000, "%s: first journey open under 1000 ms" % tag)
    await _frames(4)
    Display.apply(host)
    _check_journey_layout(map, tag)
    _check_states(map, 1, false, 0, tag)
    _check_fit(map, size, tag)
    await _check_scroll_and_picks(map, size, tag)
    await _check_big(map, size, large, tag)
    await _check_cancel(map, tag)
    # Hidden, not freed: SafeArea keeps a viewport size_changed hook on the scroll for the test run.
    host.visible = false
    await _frames(2)


func _info(level: int, unlocked: int, solved_top: bool, section: String, big_board: int = -1, big_solved: Array = []) -> Dictionary:
    return {
        "level": level, "unlocked": unlocked, "solved_top": solved_top, "in_daily": false,
        "daily_text": "Today: a lamp board", "big_solved": big_solved, "big_board": big_board, "section": section,
    }


## Stones of one pyramid in board order; `base` is the bottom row. Bottom row runs left to right,
## each row above is higher, and the top stone is centred on the bottom row.
func _check_pyramid(stones: Array, base: int, tag: String) -> void:
    var lengths: Array = []
    for n in range(base, 0, -1):
        lengths.append(n)
    var start := 0
    var rows: Array = []
    for n in lengths:
        var row: Array = []
        for k in range(n):
            row.append(stones[start + k])
        rows.append(row)
        start += n
    var bottom: Array = rows[0]
    for i in range(bottom.size()):
        expect(absf(bottom[i].get_global_rect().get_center().y - bottom[0].get_global_rect().get_center().y) < 2.0, "%s: bottom row is level" % tag)
        if i > 0:
            expect(bottom[i].get_global_rect().get_center().x > bottom[i - 1].get_global_rect().get_center().x, "%s: bottom row runs left to right" % tag)
    for r in range(1, rows.size()):
        var above: Rect2 = rows[r][0].get_global_rect()
        var below: Rect2 = rows[r - 1][0].get_global_rect()
        expect(above.get_center().y < below.get_center().y, "%s: row %d sits above row %d" % [tag, r, r - 1])
    var top: Rect2 = rows[rows.size() - 1][0].get_global_rect()
    var centre: float = (bottom[0].get_global_rect().get_center().x + bottom[bottom.size() - 1].get_global_rect().get_center().x) / 2.0
    expect(absf(top.get_center().x - centre) < 2.0, "%s: top stone is centred" % tag)
    expect(stones[0].get_global_rect().get_center().x < stones[stones.size() - 1].get_global_rect().get_center().x, "%s: stone 1 is left of the top" % tag)


func _check_journey_layout(map, tag: String) -> void:
    expect(map.buttons_journey.size() == QuarryMap.Factory.COUNT, "%s: 200 journey stones exist (%d)" % [tag, map.buttons_journey.size()])
    for chapter in range(20):
        var stones: Array = []
        for k in range(10):
            var index := chapter * 10 + k
            stones.append(map.buttons_journey[index])
            expect(map.buttons_journey[index].text == str(index + 1), "%s: stone %d is numbered %d" % [tag, index, index + 1])
        _check_pyramid(stones, 4, "%s chapter %d" % [tag, chapter + 1])
    var first: Array = []
    for k in range(10):
        first.append(map.buttons_journey[k])
    expect(first[0].get_global_rect().get_center().x < first[3].get_global_rect().get_center().x, "%s: stone 1 is bottom left" % tag)
    expect(first[9].get_global_rect().get_center().y < first[0].get_global_rect().get_center().y, "%s: stone 10 is on top" % tag)


func _check_states(map, unlocked: int, solved_top: bool, level: int, tag: String) -> void:
    for index in range(QuarryMap.Factory.COUNT):
        var item = map.buttons_journey[index]
        var solved: bool = unlocked > index + 1 or (index == QuarryMap.Factory.COUNT - 1 and solved_top)
        var open: bool = index < unlocked
        expect(item.disabled == (not open), "%s unlocked=%d: stone %d disabled is %s" % [tag, unlocked, index + 1, str(not open)])
        expect((item.icon != null) == solved, "%s unlocked=%d: stone %d solved mark" % [tag, unlocked, index + 1])
        var word := "solved" if solved else ("open now" if index == level else ("open" if open else "locked"))
        expect(item.accessibility_name == "Board %d, %s" % [index + 1, word], "%s unlocked=%d: stone %d says %s (%s)" % [tag, unlocked, index + 1, word, item.accessibility_name])


func _check_fit(map, size: Vector2i, tag: String) -> void:
    var sections: Array = map.buttons_journey.values() if map.section == "journey" else map.buttons_big.values()
    for item in sections:
        var r: Rect2 = item.get_global_rect()
        expect(r.size.x >= 44.0 and r.size.y >= 44.0, "%s: stone %s is at least 44x44 (%s)" % [tag, item.text, str(r.size)])
        expect(r.position.x >= 0.0 and r.end.x <= float(size.x), "%s: stone %s is inside the width" % [tag, item.text])


func _on_screen(map, item) -> bool:
    var view: Rect2 = map.scroll.get_global_rect()
    var r: Rect2 = item.get_global_rect()
    return r.position.y >= view.position.y - 1.0 and r.end.y <= view.end.y + 1.0


func _check_scroll_and_picks(map, size: Vector2i, tag: String) -> void:
    var picks: Array = []
    map.journey_picked.connect(func(index: int) -> void: picks.append(index))
    map.buttons_journey[5].pressed.emit()
    expect(picks == [5], "%s: pressing stone 6 emits index 5 (%s)" % [tag, str(picks)])
    map.daily_picked.connect(func() -> void: picks.append("daily"))
    map.today_button.pressed.emit()
    expect(picks.back() == "daily", "%s: today's board button emits daily_picked" % tag)
    var count_before: int = map.find_children("*", "Button", true, false).size()
    for level in [0, 36, 199]:
        var unlocked := 1 if level == 0 else (37 if level == 36 else 200)
        map.open(_info(level, unlocked, level == 199, "journey"))
        await _frames(4)
        var item = map.buttons_journey[level]
        expect(_on_screen(map, item), "%s: current stone %d is on the screen" % [tag, level + 1])
        expect(item.has_focus(), "%s: current stone %d has focus" % [tag, level + 1])
        _check_states(map, unlocked, level == 199, level, "%s level %d" % [tag, level])
        _check_fit(map, size, tag)
    var count_after: int = map.find_children("*", "Button", true, false).size()
    expect(count_after == count_before, "%s: opening again adds no stones (%d, %d)" % [tag, count_before, count_after])
    expect(map.buttons_journey.size() == QuarryMap.Factory.COUNT, "%s: still 200 journey stones" % tag)
    map.open(_info(0, 1, false, "journey"))
    await _frames(2)
    map.buttons_journey[0].pressed.emit()
    expect(picks.back() == 0, "%s: a chosen board emits its index" % tag)
    var on_screen := _on_screen(map, map.buttons_journey[0])
    expect(on_screen, "%s: stone 1 is on the screen after open" % tag)


func _check_big(map, size: Vector2i, large: bool, tag: String) -> void:
    var picks: Array = []
    map.big_picked.connect(func(board: int) -> void: picks.append(board))
    var t0 := Time.get_ticks_msec()
    map.open(_info(0, 1, false, "big", 44, [0, 1, 2]))
    var big_ms := Time.get_ticks_msec() - t0
    print("%s first big open ms=%d" % [tag, big_ms])
    expect(big_ms < 1000, "%s: first big open under 1000 ms" % tag)
    await _frames(4)
    Display.apply(map)
    expect(map.buttons_big.size() == QuarryMap.BIG_COUNT, "%s: 60 big stones exist (%d)" % [tag, map.buttons_big.size()])
    for panel in range(4):
        var stones: Array = []
        for k in range(15):
            var index := panel * 15 + k
            stones.append(map.buttons_big[index])
            var solved := index <= 2
            expect(map.buttons_big[index].text == str(index + 1) and (map.buttons_big[index].icon != null) == solved, "%s: big stone %d text" % [tag, index + 1])
            expect(not map.buttons_big[index].disabled, "%s: big stone %d is open" % [tag, index + 1])
        _check_pyramid(stones, 5, "%s big panel %d" % [tag, panel + 1])
    _check_fit(map, size, tag)
    expect(_on_screen(map, map.buttons_big[44]), "%s: current big pyramid 45 is on the screen" % tag)
    expect(map.tab_big.accessibility_description == "Selected" and map.tab_journey.accessibility_description == "", "%s: the big tab is marked selected" % tag)
    map.buttons_big[7].pressed.emit()
    expect(picks == [7], "%s: pressing big pyramid 8 emits board 7" % tag)
    map.open(_info(0, 1, false, "journey"))
    await _frames(2)
    expect(map.tab_journey.accessibility_description == "Selected", "%s: back on the journey the journey tab is selected" % tag)


func _check_cancel(map, tag: String) -> void:
    var closes: Array = []
    map.closed.connect(func() -> void: closes.append(true))
    var key := InputEventAction.new()
    key.action = "ui_cancel"
    key.pressed = true
    root.push_input(key)
    await _frames(2)
    expect(not map.visible, "%s: ui_cancel closes the map" % tag)
    expect(closes.size() == 1, "%s: closing emits closed once (%d)" % [tag, closes.size()])
    map.close()
    expect(closes.size() == 1, "%s: closing twice emits closed once" % tag)
