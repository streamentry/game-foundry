extends SceneTree
## Three-step first-board coach: step order, the turn-count fallback, persistence and corrupt files.
const Coach = preload("res://scripts/coach.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog: SceneTreeTimer = create_timer(60.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")


func _watchdog() -> void:
    push_error("coach test watchdog")
    quit(1)


func _run() -> void:
    var c = Coach.new()
    c.reset()
    expect(c.step == 0 and not c.done, "fresh coach is at step 0 and not done")
    expect(not c.text().is_empty(), "fresh coach shows a line")
    expect(c.counter() == "Step 1 of 3", "fresh counter reads Step 1 of 3")

    # First turn moves to step 1; the counter follows.
    expect(c.advance_on("turn"), "first turn moves to step 1")
    expect(c.step == 1, "step is 1 after the first turn")
    expect(c.counter() == "Step 2 of 3", "counter reads Step 2 of 3")

    # Two turns with no connection gain stay on step 1; the third moves on.
    c.reset()
    c.advance_on("turn")
    expect(c.step == 1, "first turn reaches step 1")
    c.advance_on("turn")
    expect(c.step == 1, "first turn in step 1 without a gain stays on step 1")
    c.advance_on("turn")
    expect(c.step == 1, "second turn in step 1 without a gain stays on step 1")
    c.advance_on("turn")
    expect(c.step == 2, "third turn in step 1 without a gain reaches step 2")

    # A connecting turn moves on at once.
    c.reset()
    c.advance_on("turn")
    expect(c.advance_on("turn", 1), "a turn that joins pipes reaches step 2")
    expect(c.step == 2, "connecting turn leaves coach at step 2")

    # A hint at step 2 finishes the coach and clears its text.
    expect(c.advance_on("hint"), "hint at step 2 finishes the coach")
    expect(c.done, "coach is done after a hint at step 2")
    expect(c.text() == "", "finished coach shows no line")
    expect(c.counter() == "", "finished coach shows no counter")

    # Persistence: a new instance loads the done state from disk.
    var reloaded = Coach.new()
    reloaded.load_from_disk()
    expect(reloaded.done and reloaded.step == 2, "done state persists across instances")

    # Corrupt file falls back to step 0, not done.
    var file := FileAccess.open(Coach.FILE_PATH, FileAccess.WRITE)
    file.store_string("{bad")
    file.close()
    var corrupt = Coach.new()
    corrupt.load_from_disk()
    expect(corrupt.step == 0 and not corrupt.done, "corrupt file loads as step 0, not done")

    # Solving at step 0 finishes the coach.
    c.reset()
    expect(c.advance_on("solve"), "solve at step 0 finishes the coach")
    expect(c.done, "solve at step 0 marks the coach done")

    c.reset()
    corrupt.reset()
    expect(not FileAccess.file_exists(Coach.FILE_PATH), "reset leaves no coach file behind")
    print("coach checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
