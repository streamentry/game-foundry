extends SceneTree
## Over-target counters say so in text ("4/3 +1"), not by colour alone (X1, A2).
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _clean() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _run() -> void:
    _clean()
    expect(Main.counter_text(2, 3) == "2/3", "under target reads current/target")
    expect(Main.counter_text(3, 3) == "3/3 OK", "matched reads OK")
    expect(Main.counter_text(4, 3) == "4/3 +1", "over target states the excess")
    expect(Main.counter_text(2, 0) == "2/0 +2", "zero line over target states the excess")
    var app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await process_frame
    # Fill every thermometer fully: some line must exceed its target on board 1.
    for t in range(app.level["tubes"].size()):
        app._set_entry(t, 2)
    var over_found: bool = false
    for i in range(4):
        for pair in [[app.row_labels[i], int(app.level["rows"][i])], [app.col_labels[i], int(app.level["cols"][i])]]:
            var label: Label = pair[0]
            var actual: int = int(label.text.split("/")[0])
            if actual > int(pair[1]):
                over_found = true
                expect(label.text.ends_with("+%d" % (actual - int(pair[1]))), "over counter shows +excess: " + label.text)
                expect(label.accessibility_name.contains("too many"), "over counter is spoken as too many")
            expect(label.get_theme_font_size("font_size") >= 16, "counter text stays at least 16 px")
    expect(over_found, "a full rack overfills at least one line on board 1")
    app._restart()
    expect(app.row_labels[0].accessibility_name.begins_with("Row 1: 0 of"), "row counter has a spoken name")
    expect(app.col_labels[0].accessibility_name.begins_with("Column 1: 0 of"), "column counter has a spoken name")
    app.queue_free()
    await process_frame
    _clean()
    print("Counter text: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
