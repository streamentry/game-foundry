extends SceneTree
## Joined pairs: a pen chip shows a tick once its route is complete, and the progress
## line counts joined pairs. Checks the pure count, then the live board and a 375 px
## phone width with five pen chips.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    call_deferred("_run")

## Paints every editable square whose reference solution uses `pen`.
func _paint_pen(app, pen: int) -> void:
    var answer: Array = Factory.reference_solution(int(app.state["level"]))
    var blank: Array = Rules.blank(app.level)
    for p in range(answer.size()):
        if int(blank[p]) == 0 and int(answer[p]) == pen:
            app.pen = pen
            app._paint(p)

## Paints every editable square with its reference pen.
func _paint_all(app) -> void:
    var answer: Array = Factory.reference_solution(int(app.state["level"]))
    var blank: Array = Rules.blank(app.level)
    for p in range(answer.size()):
        if int(blank[p]) == 0:
            app.pen = int(answer[p])
            app._paint(p)

func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

    # Pure count on level 0.
    var level0: Dictionary = Factory.make(0)
    var blank0: Array = Rules.blank(level0)
    var ref0: Array = Factory.reference_solution(0)
    var pairs0: int = Rules.pair_count(level0)
    expect(Rules.joined_count(level0, blank0) == 0, "blank board joins no pairs")
    expect(Rules.joined_count(level0, ref0) == pairs0, "reference solution joins every pair")
    var partial: Array = blank0.duplicate()
    for p in range(ref0.size()):
        if int(partial[p]) == 0 and int(ref0[p]) == 1:
            partial[p] = 1
    expect(Rules.route_complete(level0, partial, 1), "pen 1 squares alone complete route 1")
    var expected_partial: int = 0
    for colour in range(1, pairs0 + 1):
        if Rules.route_complete(level0, partial, colour):
            expected_partial += 1
    expect(Rules.joined_count(level0, partial) == expected_partial, "joined_count matches per-pen routes")
    expect(Rules.joined_count(level0, partial) >= 1, "one joined pair counted")

    # Live board: join pen 1 on the first puzzle.
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.palette_row.get_child_count() == pairs0, "one chip per pair on board 0")
    expect(not app.palette_row.get_child(0).text.contains("✓"), "no tick before pen 1 is joined")
    _paint_pen(app, 1)
    var chip1: Button = app.palette_row.get_child(0)
    var chip2: Button = app.palette_row.get_child(1)
    expect(chip1.text.contains("✓"), "joined pen 1 chip shows a tick")
    expect(chip1.accessibility_name.contains("joined"), "joined pen 1 chip is named as joined")
    expect(not chip2.text.contains("✓"), "unjoined pen 2 chip has no tick")
    expect(not chip2.accessibility_name.contains("joined"), "unjoined pen 2 chip is not named joined")
    expect(app.progress_label.text.contains("1 of %d pairs joined" % pairs0),
        "progress line counts joined pairs: " + app.progress_label.text)
    expect(not app.progress_label.text.contains("correct"), "copy never says correct")

    # Width: a five-pair board fully painted, at 375 px wide.
    var index: int = -1
    for i in range(Factory.COUNT):
        if Rules.pair_count(Factory.make(i)) == 5:
            index = i
            break
    expect(index >= 0, "a five-pair board exists")
    if index < 0:
        quit(1)
        return
    # Same instance as above: a freed scene would leave its safe-area resize hook behind.
    app.state["unlocked"] = Factory.COUNT
    Progress.set_level(app.state, index)
    app._load_level()
    _paint_all(app)
    app._refresh()
    root.size = Vector2i(375, 667)
    await process_frame
    await process_frame
    expect(app.palette_row.get_child_count() == 5, "five chips on the five-pair board")
    var row_width: float = app.palette_row.get_combined_minimum_size().x
    var chip_dbg := []
    for chip_node in app.palette_row.get_children():
        var cb := chip_node as Button
        chip_dbg.append("'%s' min %d font %s fs %d" % [cb.text, int(cb.get_combined_minimum_size().x), cb.get_theme_font("font").get_font_name(), cb.get_theme_font_size("font_size")])
    expect(row_width <= 343.0, "DBG pen chips fit 375 px width (min width %.1f) sep %d: %s" % [row_width, app.palette_row.get_theme_constant("separation"), " | ".join(chip_dbg)])
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Joined: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
