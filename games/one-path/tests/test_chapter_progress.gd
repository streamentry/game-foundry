extends SceneTree
## Chapter trail strip: pure progress reads (marks, counts, corrupt files) and the real scene
## label and strip after solving board 1.

const ChapterProgress = preload("res://scripts/chapter_progress.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Factory = preload("res://scripts/graph_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Coach = preload("res://scripts/coach.gd")

const TEMP_PATH := "user://test_chapter_milestones.json"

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
        push_error("chapter progress watchdog")
        quit(1))
    call_deferred("_run")


func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _check_file_reads() -> void:
    _remove(TEMP_PATH)
    expect(ChapterProgress.solved_keys(TEMP_PATH).is_empty(), "missing file gives no solved keys")
    _write(TEMP_PATH, "{not valid json")
    expect(ChapterProgress.solved_keys(TEMP_PATH).is_empty(), "corrupt JSON gives no solved keys")
    _write(TEMP_PATH, "{\"solved\": \"x\"}")
    expect(ChapterProgress.solved_keys(TEMP_PATH).is_empty(), "non-array solved gives no solved keys")
    _write(TEMP_PATH, "[\"0\", \"1\"]")
    expect(ChapterProgress.solved_keys(TEMP_PATH).is_empty(), "non-dictionary root gives no solved keys")
    _write(TEMP_PATH, "{\"solved\": [\"0\", \"20\"]}")
    var keys: Dictionary = ChapterProgress.solved_keys(TEMP_PATH)
    expect(keys.size() == 2 and keys.has("0") and keys.has("20"), "valid file gives its solved keys")
    _remove(TEMP_PATH)


func _check_marks() -> void:
    var count: int = Factory.COUNT
    var first: Array = ChapterProgress.chapter_marks(1, count, {})
    expect(first.size() == 10, "chapter one has ten marks")
    for i in range(first.size()):
        expect(first[i]["number"] == i + 1, "chapter one mark %d numbered %d" % [i, i + 1])
        expect(first[i]["current"] == (i == 0), "only board 1 is current in chapter one")
        expect(not first[i]["solved"], "no board solved in an empty set")

    var middle: Array = ChapterProgress.chapter_marks(25, count, {"20": true})
    expect(middle.size() == 10, "chapter three has ten marks")
    expect(middle[0]["number"] == 21 and middle[9]["number"] == 30, "chapter three runs 21 to 30")
    expect(middle[0]["solved"], "key 20 marks board 21 solved")
    expect(not middle[1]["solved"], "board 22 stays unsolved")
    var current_numbers: Array = []
    for mark in middle:
        if mark["current"]:
            current_numbers.append(mark["number"])
    expect(current_numbers == [25], "only board 25 is current in chapter three")

    var last: Array = ChapterProgress.chapter_marks(190, count, {})
    expect(last.size() == 10, "last chapter has ten marks")
    expect(last[0]["number"] == 181 and last[9]["number"] == 190, "last chapter runs 181 to 190")

    var short: Array = ChapterProgress.chapter_marks(21, 25, {})
    expect(short.size() == 5, "a short final chapter has only its real boards")


func _check_counts() -> void:
    var count: int = Factory.COUNT
    # "0" and "1" are chapter one, "10" is board 11 in chapter two, "25" and "200" are elsewhere.
    var solved: Dictionary = {"0": true, "1": true, "10": true, "25": true, "200": true}
    expect(ChapterProgress.count_text(5, count, solved) == "2 of 10 solved",
        "count text counts only chapter one keys")
    expect(ChapterProgress.count_text(15, count, solved) == "1 of 10 solved",
        "count text counts only chapter two keys")
    expect(ChapterProgress.summary(5, count, solved) == "2 of 10 solved in %s" % Chapters.name_of(5),
        "summary names the chapter and counts its keys")
    expect(ChapterProgress.count_text(5, count, {}) == "0 of 10 solved", "empty set counts zero")


func _run() -> void:
    _check_file_reads()
    _check_marks()
    _check_counts()
    _scene_check()


func _scene_check() -> void:
    Milestones.clear_all()
    _remove(Progress.FILE_PATH)
    _remove(Coach.PATH)
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        _finish()
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame

    expect(app.chapter_strip != null, "chapter strip exists")
    expect(app.chapter_strip.visible, "chapter strip is visible on a journey board")
    expect(app.chapter_strip.marks.size() == 10, "strip shows the ten boards of chapter one")
    expect(app.chapter_label.text.contains("0 of 10 solved"), "chapter label shows 0 of 10 solved")
    expect(app.chapter_strip.accessibility_name == "0 of 10 solved in %s" % Chapters.name_of(1),
        "strip accessibility name gives the summary")

    for node in Factory.reference_trail(0):
        app._select_node(int(node))
    expect(app.chapter_label.text.contains("1 of 10 solved"), "chapter label shows 1 of 10 solved after board 1")
    expect(app.chapter_strip.marks[0]["solved"], "strip marks board 1 solved")

    app.queue_free()
    await process_frame
    _remove(Progress.FILE_PATH)
    _remove(Coach.PATH)
    Milestones.clear_all()
    _finish()


func _finish() -> void:
    _remove(TEMP_PATH)
    _remove(Milestones.PATH)
    _remove(Progress.FILE_PATH)
    _remove(Coach.PATH)
    print("Chapter progress: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
