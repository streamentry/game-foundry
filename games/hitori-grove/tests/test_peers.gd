extends SceneTree
## Repeat marks. Rules.peers must match a brute-force walk of each square's row and
## column. On the real scene a focused square shows a PeerDot on exactly its repeats,
## the status names the unshaded repeats, and restart or a new board clears every dot.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const PEER_LEVELS := [0, 12, 24, 60, 83]

var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _clean() -> void:
    HintLog.clear_all()
    # A daily board left open by an earlier test would be resumed on start.
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

## Independent of Rules.peers: collects the row and column cells, drops the square
## itself and duplicates, keeps the same number, and sorts.
func _brute_peers(level: Dictionary, index: int) -> Array:
    var n: int = int(level["size"])
    var row: int = int(index / n)
    var col: int = index % n
    var seen: Dictionary = {}
    for c in range(n):
        seen[row * n + c] = true
        seen[c * n + col] = true
    seen.erase(index)
    var out: Array = []
    for candidate in seen.keys():
        if int(level["numbers"][int(candidate)]) == int(level["numbers"][index]):
            out.append(int(candidate))
    out.sort()
    return out

func _pure_checks() -> void:
    for idx in PEER_LEVELS:
        var level: Dictionary = Factory.make(idx)
        var total: int = int(level["size"]) * int(level["size"])
        for i in range(total):
            var got: Array = Rules.peers(level, i)
            expect(got == _brute_peers(level, i), "peers match brute force on level %d square %d" % [idx, i])
            expect(not got.has(i), "peers exclude the square itself on level %d square %d" % [idx, i])
            var sorted_copy: Array = got.duplicate()
            sorted_copy.sort()
            expect(got == sorted_copy, "peers are sorted on level %d square %d" % [idx, i])
        expect(Rules.peers(level, -1).is_empty() and Rules.peers(level, total).is_empty(),
            "out-of-range peers are empty on level %d" % idx)

## True when every cell's PeerDot is visible exactly for the squares in `repeats`.
func _dots_match(app: Node, repeats: Array) -> bool:
    for i in range(app.cells.size()):
        var dot := (app.cells[i] as Node).get_node_or_null("PeerDot") as Control
        if dot == null or dot.mouse_filter != Control.MOUSE_FILTER_IGNORE:
            return false
        if dot.visible != repeats.has(i):
            return false
    return true

func _status_has_sentence(app: Node) -> bool:
    return app.status_label.text.contains("in this row and column.")

func _scene_checks(app: Node) -> void:
    var focus: int = -1
    for i in range(app.cells.size()):
        if Rules.peers(app.level, i).size() > 0:
            focus = i
            break
    expect(focus >= 0, "board 0 has a repeated number to focus")
    if focus < 0:
        return
    var repeats: Array = Rules.peers(app.level, focus)
    var number: int = int(app.level["numbers"][focus])

    app._tap(focus)
    expect(app.state["entries"][focus] == 1, "first tap shades the focused square")
    expect(_dots_match(app, repeats), "dots sit on exactly the repeats after a shade")
    expect(not _status_has_sentence(app), "no repeat sentence while the focused square is shaded")

    app._tap(focus)
    expect(app.state["entries"][focus] == 2, "second tap marks keep")
    expect(_dots_match(app, repeats), "dots stay on the repeats after a keep mark")
    var sentence: String = tr("Number %d: %d more unshaded in this row and column.") % [number, repeats.size()]
    expect(app.status_label.text.contains(sentence), "status names the %d unshaded repeats" % repeats.size())

    for i in range(app.cells.size()):
        var repeat_count: int = Rules.peers(app.level, i).size()
        var expected_desc: String = ""
        if repeat_count > 0:
            expected_desc = tr("Repeated %d times in its row and column.") % repeat_count
        expect(app.cells[i].accessibility_description == expected_desc,
            "accessibility description on square %d" % i)

    # Keyboard focus moves the dots without a tap.
    var other: int = repeats[0]
    app.cells[other].grab_focus()
    await process_frame
    expect(app.focus_index == other, "keyboard focus on a repeat moves the focus index")
    expect(_dots_match(app, Rules.peers(app.level, other)), "dots follow keyboard focus")

    app._restart()
    await process_frame
    expect(app.focus_index == -1, "restart clears the focus index")
    expect(_dots_match(app, []), "restart clears every dot")
    expect(not _status_has_sentence(app), "restart clears the repeat sentence")

    # A solved board shows no dots and no repeat sentence.
    for id in Factory.reference_shades(0):
        app._tap(int(id))
    expect(Rules.complete(app.level, app.state["entries"]), "reference shades solve board 0")
    expect(_dots_match(app, []), "a solved board shows no dots")
    expect(not _status_has_sentence(app), "a solved board shows no repeat sentence")

    app._restart()
    app._tap(focus)
    expect(_dots_match(app, repeats), "dots return after a new tap on the open board")
    app._load_level()
    await process_frame
    expect(app.focus_index == -1, "loading a board clears the focus index")
    expect(_dots_match(app, []), "loading a board clears every dot")

func _run() -> void:
    _clean()
    _pure_checks()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene can load")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame
    await _scene_checks(app)
    app.queue_free()
    await process_frame
    _clean()
    print("PEERS: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
