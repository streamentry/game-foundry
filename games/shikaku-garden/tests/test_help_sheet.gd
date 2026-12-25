extends SceneTree
## The "?" help sheet of the journey: it opens over the board, explains the marks without the big
## gardens' "Gentle" line, closes back to the same button, and the reason behind the last hint comes
## and goes. Also the text budget of the first screen, the fit of the first and largest journey boards
## at phone sizes, and the first-board line.
const Journey = preload("res://scripts/progress.gd")
const BigProgress = preload("res://scripts/big_progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/level_factory.gd")
const MIN_PT: float = 44.0
## The old screen had 56 words here, symbols not counted.
const WORD_BUDGET: int = 24
const FIRST_LINE: String = "Drag from corner to corner. The badge counts the squares."
const PHONES: Array = [Vector2i(375, 667), Vector2i(414, 896)]
const STEP_SENTENCES: Array = [
    "Drag from corner to corner. The badge counts the squares.",
    "Each rectangle holds one number and covers that many squares.",
    "Fill the whole garden and it flowers.",
]
const GOOD_TO_KNOW: Array = [
    "Good to know",
    "Tap a rectangle to lift it. Lay a new one over it to replace it.",
    "You can also tap two opposite corners.",
    "A circled number and yellow squares show what a hint is about.",
    "Every garden has one answer, and you never have to guess.",
]
var checks: int = 0
var failures: int = 0
var app: Node


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(120.0).timeout.connect(func() -> void:
        push_error("help sheet watchdog")
        quit(1))
    call_deferred("_run")


func _clear() -> void:
    BigProgress.clear_all()
    DailyBoard.clear_all()
    HintLog.clear_all()
    Display.clear_saved()
    for path in [Journey.FILE_PATH, "user://settings.json"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
    for i in range(frames):
        await process_frame


## A fresh journey on garden 1 with no saves.
func _fresh() -> void:
    if is_instance_valid(app):
        app.queue_free()
        await _settle(2)
    _clear()
    app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _settle()


## Moves the journey to garden `index` (0-based) and rebuilds the board.
func _garden(index: int) -> void:
    app.state["unlocked"] = Factory.COUNT - 1
    Journey.change_level(app.state, index)
    app._save()
    app._load_puzzle()
    await _settle(2)


func _close_button(sheet: Control) -> Button:
    for node in sheet.find_children("*", "Button", true, false):
        if (node as Button).text == "Close":
            return node
    return null


func _run() -> void:
    _clear()
    await _sheet()
    await _big_sheet()
    await _why()
    await _language()
    await _budget()
    await _first_line()
    await _fits()
    if is_instance_valid(app):
        app.queue_free()
        await _settle(2)
    _clear()
    print("help sheet: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _sheet() -> void:
    await _fresh()
    var help_button: Button = app.help_button
    expect(help_button.accessibility_name == "Help", "the ? button is named Help (got \"%s\")" % help_button.accessibility_name)
    expect(help_button.size.x >= MIN_PT and help_button.size.y >= MIN_PT, "? is at least 44x44 (got %s)" % str(help_button.size))
    expect(help_button.is_visible_in_tree(), "? is shown on the journey")
    help_button.pressed.emit()
    expect(app.help.visible and not app.journey_view.visible, "? shows the sheet and hides the journey")
    var pictures: int = 0
    var words: String = ""
    for node in app.help.find_children("*", "Control", true, false):
        if node.has_method("show_garden"):
            pictures += 1
        if node is Label:
            words += (node as Label).text + "\n"
    expect(pictures == 3, "the sheet has three pictures (got %d)" % pictures)
    for sentence in STEP_SENTENCES + GOOD_TO_KNOW:
        expect(words.contains(sentence), "the sheet says: \"%s\"" % sentence)
    expect(not words.contains("Gentle looks at one number"), "the journey sheet leaves out the Gentle line")
    _close_button(app.help).pressed.emit()
    expect(not app.help.visible and app.journey_view.visible, "Close returns to the journey")
    expect(root.gui_get_focus_owner() == help_button, "focus returns to ? after Close")
    help_button.pressed.emit()
    # Escape is bound to ui_cancel by default; a key event reaches _unhandled_key_input, an action event does not.
    var escape := InputEventKey.new()
    escape.keycode = KEY_ESCAPE
    escape.physical_keycode = KEY_ESCAPE
    escape.pressed = true
    root.push_input(escape)
    await _settle(2)
    expect(not app.help.visible and app.journey_view.visible, "ui_cancel closes the sheet")


func _big_sheet() -> void:
    var found: bool = false
    for label in app.big_gardens.help.find_children("*", "Label", true, false):
        found = found or (label as Label).text.begins_with("Gentle looks at one number at a time.")
    expect(found, "the Big gardens sheet still has its Gentle line")


func _why() -> void:
    await _fresh()
    expect(app.help.why == "", "no hint reason before any hint")
    app.hint_button.pressed.emit()
    var reason: String = app.help.why
    expect(reason != "" and not reason.contains("Tap Hint again"), "a hint sets the reason (got \"%s\")" % reason)
    expect(app.status.text.begins_with(reason), "the reason is the hint's own sentence")
    app.help_button.pressed.emit()
    expect(app.help._why_title.visible and app.help._why_text.visible and app.help._why_text.text == reason,
        "? shows Why the last hint works after a hint")
    app.help.close()
    app.restart_button.pressed.emit()
    expect(app.help.why == "", "Restart forgets the reason")
    app.help_button.pressed.emit()
    expect(not app.help._why_title.visible, "the reason is hidden after Restart")
    app.help.close()


## After a language change the screen is rebuilt; the "?" sheet still opens and closes.
func _language() -> void:
    await _fresh()
    app.set_language("de")
    await _settle(4)
    app.help_button.pressed.emit()
    expect(app.help.visible and not app.journey_view.visible, "? opens after a language change")
    app.help.close()
    expect(not app.help.visible and app.journey_view.visible, "Close works after a language change")
    expect(root.gui_get_focus_owner() == app.help_button, "focus returns to ? after a language change")
    # The locale stays for the whole process; the English checks below need the device language back.
    app.set_language("")
    await _settle(2)


## Text on the first screen with the sheet closed: labels whose top is inside the screen, except the status line.
func _budget() -> void:
    await _fresh()
    root.size = Vector2i(375, 667)
    await _settle()
    var screen: Rect2 = root.get_visible_rect()
    var words: int = 0
    var texts: Array = []
    for node in app.find_children("*", "Label", true, false):
        var label := node as Label
        if label == app.status or not label.is_visible_in_tree():
            continue
        if label.get_global_rect().position.y < screen.size.y:
            for word in label.text.replace("\n", " ").split(" ", false):
                words += 1 if word != "•" else 0
            texts.append(label.text)
    print("text budget: %d words on the first screen: %s" % [words, " | ".join(texts)])
    expect(words <= WORD_BUDGET, "the first screen has at most %d words (got %d)" % [WORD_BUDGET, words])


func _first_line() -> void:
    await _fresh()
    expect(app.status.text == FIRST_LINE, "garden 1 shows the first-board line (got \"%s\")" % app.status.text)
    app._tap_cell(0, 0)
    expect(app.status.text != FIRST_LINE, "the first-board line goes once a corner is chosen")
    await _garden(1)
    expect(app.status.text != FIRST_LINE and app.status.text == "", "garden 2 shows no first-board line (got \"%s\")" % app.status.text)


## Garden 1 (4x4) and garden 100 (7x7) on both phone sizes: everything named is on screen, squares are big enough.
func _fits() -> void:
    for index in [0, Factory.COUNT - 1]:
        for size in PHONES:
            root.size = size
            await _settle()
            await _garden(index)
            var screen: Rect2 = root.get_visible_rect().grow(1.0)
            var label: String = "garden %d at %dx%d" % [index + 1, size.x, size.y]
            var frame: Control = app.grid.get_parent() as Control
            var items: Array = [["board frame", frame], ["progress", app.progress_label], ["status", app.status],
                ["Undo", app.undo_button], ["Hint", app.hint_button], ["Restart", app.restart_button]]
            for item in items:
                var control: Control = item[1]
                expect(control.is_visible_in_tree() and screen.encloses(control.get_global_rect()),
                    "%s: %s is fully on screen (%s)" % [label, item[0], str(control.get_global_rect())])
            for cell in app.cell_buttons:
                var c := cell as Control
                expect(c.size.x >= MIN_PT and c.size.y >= MIN_PT, "%s: squares are at least 44 px (got %s)" % [label, str(c.size)])
            print("%s: %d squares, side %d, board %s" % [label, app.cell_buttons.size(), app.cell_side, str(frame.get_global_rect())])
