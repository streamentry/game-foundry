extends SceneTree
## Play first (AGENTS.md): few words on the play screen, and the rules, the marks and the last
## hint's reason one tap away behind "?", on the journey boards and on the big pyramids.
const WORD_BUDGET := 14   # status line, chapter line and title; buttons and stones do not count

const BigProgress = preload("res://scripts/big_progress.gd")
const BigFactory = preload("res://scripts/big_factory.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _clean() -> void:
    for file in DirAccess.get_files_at("user://"):
        DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func _words(page: Node) -> int:
    var count := 0
    for node in page.find_children("*", "Label", true, false):
        if (node as Label).is_visible_in_tree():
            for word in (node as Label).text.split(" ", false):
                count += 1 if word.length() > 1 or word.is_valid_int() else 0
    return count


func _on_screen(button: Control, size: Vector2i) -> bool:
    var box := button.get_global_rect()
    return box.size.x >= 44.0 and box.size.y >= 44.0 and Rect2(Vector2.ZERO, size).encloses(box)


func _run() -> void:
    for size in [Vector2i(375, 667), Vector2i(414, 896)]:
        _clean()
        root.size = size
        root.content_scale_size = size
        var app = load("res://scenes/main.tscn").instantiate()
        root.add_child(app)
        app.set_reduced_motion(true)
        for i in 4:
            await process_frame
        for button in [app.help_button, app.map_button, app.menu_button]:
            expect(_on_screen(button, size) and button.accessibility_name != "", "%s: header button \"%s\" can be hit" % [size, button.accessibility_name])
        app._skip_coach()
        await process_frame
        expect(_words(app) <= WORD_BUDGET, "%s: %d words on the play screen, budget %d" % [size, _words(app), WORD_BUDGET])
        await _help(app, "journey", app.help_button, app.hint_button)
        var progress: Dictionary = BigProgress.with_entries(BigProgress.fresh(), 0, BigFactory.reference_solution(0))
        BigProgress.save(progress)   # the first big pyramid is done, so its one instruction is gone
        app._pick_big(4)
        for i in 3:
            await process_frame
        expect(_on_screen(app.big._help, size), "%s: \"?\" on a big pyramid can be hit" % size)
        expect(_words(app.big) <= WORD_BUDGET, "%s: %d words on a big pyramid, budget %d" % [size, _words(app.big), WORD_BUDGET])
        await _help(app, "big", app.big._help, app.big.hint_button)
        expect(app.big.visible, "%s: the help closes back to the big pyramid" % size)
        app.Look.clear_pages(app)
        app.queue_free()
        await process_frame
    _clean()
    print("help sheet and text budget checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


## Opens the sheet before a hint, after its first press and after the second.
func _help(app: Node, mode: String, help_button: Button, hint_button: Button) -> void:
    help_button.pressed.emit()
    await process_frame
    var text := _text(app.help)
    expect(app.help.visible and text.contains("Tap Hint while you play."), mode + ": without a hint the reason is still empty")
    for mark in ["A clue. It never changes.", "These numbers do not add up.", "Part of a finished pyramid."]:
        expect(text.contains(mark), "%s: the key explains \"%s\"" % [mode, mark])
    app.help.close_button.pressed.emit()
    expect(not app.help.visible, mode + ": one tap closes the help")
    expect(help_button.has_focus() or hint_button.has_focus(), mode + ": closing the help gives the focus back")
    hint_button.pressed.emit()
    var nudge: String = app.big.why if mode == "big" else app.why
    help_button.pressed.emit()
    await process_frame
    expect(nudge != "" and _text(app.help).contains(nudge), mode + ": \"Why?\" gives the hint's reason")
    app.help.close()
    hint_button.pressed.emit()
    var full: String = app.big.why if mode == "big" else app.why
    expect(full.begins_with(nudge) and full.length() > nudge.length(), mode + ": the answer joins the reason only after the second press")


func _text(page: Node) -> String:
    var lines: PackedStringArray = []
    for node in page.find_children("*", "Label", true, false):
        lines.append((node as Label).text)
    return "\n".join(lines)
