extends SceneTree
## Chapter pips: pure state mapping, drawing geometry and the scene wiring in level mode.

const ChapterPips = preload("res://scripts/chapter_pips.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/binary_rules.gd")

const SAVE_PATH: String = "user://takuzu_progress_v1.json"

var checks: int = 0
var failures: int = 0


func _expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _clear_state() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
    Milestones.clear_all()
    DailyBoard.clear_all()
    HintLog.clear_all()


func _run() -> void:
    # Pure: state mapping.
    var first: Dictionary = ChapterPips.states_for(1, [], 120, 10)
    var first_states: Array = first["states"]
    _expect(first_states.size() == 10, "chapter of level 1 has 10 pips")
    _expect(first_states.all(func(s: int) -> bool: return s == ChapterPips.OPEN), "nothing solved gives all open pips")
    _expect(int(first["current"]) == 0, "level 1 is the first pip")
    _expect(int(first["first"]) == 1, "chapter of level 1 starts at board 1")
    _expect(int(first["solved_count"]) == 0, "nothing solved gives count 0")

    var mid: Dictionary = ChapterPips.states_for(13, [11, 12, 15], 120, 10)
    var mid_states: Array = mid["states"]
    _expect(int(mid["first"]) == 11, "level 13 is in the chapter starting at 11")
    _expect(int(mid["current"]) == 2, "level 13 is the third pip of its chapter")
    _expect(mid_states[0] == ChapterPips.SOLVED, "board 11 is a solved pip")
    _expect(mid_states[1] == ChapterPips.SOLVED, "board 12 is a solved pip")
    _expect(mid_states[4] == ChapterPips.SOLVED, "board 15 is a solved pip")
    _expect(mid_states[2] == ChapterPips.OPEN and mid_states[3] == ChapterPips.OPEN, "unsolved boards stay open")
    _expect(int(mid["solved_count"]) == 3, "three solved boards are counted")

    var last: Dictionary = ChapterPips.states_for(120, [], 120, 10)
    _expect(int(last["current"]) == 9, "level 120 is the last pip")
    _expect(int(last["first"]) == 111, "last chapter starts at board 111")

    var short: Dictionary = ChapterPips.states_for(25, [], 25, 10)
    var short_states: Array = short["states"]
    _expect(short_states.size() == 5, "a short last chapter has only the boards that exist")
    _expect(int(short["first"]) == 21, "short chapter starts at board 21")
    _expect(int(short["current"]) == 4, "level 25 is the last pip of the short chapter")

    # Drawing geometry.
    var pips: ChapterPips = ChapterPips.new()
    pips.size = Vector2(324, 24)
    pips.show_states(first_states, 0)
    var left: Vector2 = pips.pip_center(0)
    var right: Vector2 = pips.pip_center(9)
    _expect(left.x < right.x, "pips run left to right")
    _expect(absf((pips.pip_center(1).x - left.x) - 22.0) < 0.001, "pip centres are 22 px apart")
    _expect(absf((left.x + right.x) / 2.0 - 162.0) < 0.5, "the pip group is centred horizontally")
    _expect(left.x - 10.0 >= 0.0 and right.x + 10.0 <= 324.0, "all pips and the outer ring fit the width")
    _expect(absf(left.y - 12.0) < 0.001, "pips sit on the vertical centre")
    pips.free()

    # Scene: daily mode hides the pips; level mode shows and fills them.
    _clear_state()
    Milestones.record("3", 120)
    var scene: PackedScene = load("res://scenes/main.tscn")
    _expect(scene != null, "main scene loads")
    if scene == null:
        quit(1)
        return
    var app: Control = scene.instantiate()
    root.add_child(app)
    await process_frame

    _expect(app.chapter_pips.visible == false, "chapter pips are hidden in daily mode")

    app._open_level(1)
    await process_frame
    _expect(app.chapter_pips.visible == true, "chapter pips are visible in level mode")
    _expect(app.chapter_pips.states.size() == 10, "level 1 shows 10 pips")
    _expect(app.chapter_pips.current == 0, "level 1 highlights the first pip")
    _expect(app.chapter_pips.states[0] == ChapterPips.OPEN, "board 1 starts as an open pip")
    _expect(app.chapter_pips.mouse_filter == Control.MOUSE_FILTER_IGNORE, "chapter pips ignore the mouse")

    var size: int = int(app.puzzle["size"])
    for r in range(size):
        for c in range(size):
            if app.puzzle["givens"][r][c] == -1 and app.board[r][c] == -1:
                app._apply_move(r, c, int(app.puzzle["solution"][r][c]))
    _expect(Rules.is_solved(app.board), "board 1 is solved through moves")
    _expect(app.chapter_pips.states[0] == ChapterPips.SOLVED, "the current pip fills when board 1 is solved")
    _expect(app.journey_solved.has(1), "solving board 1 records it in journey_solved")

    _clear_state()
    app.queue_free()
    await process_frame

    print("chapter pips checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
