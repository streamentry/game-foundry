extends SceneTree
## A finger that starts on a button must scroll the page under it, and a tap that moves a
## little must still press. Real events go through the window, as on a phone.
const Progress = preload("res://scripts/big_progress.gd")
const Journey = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Display = preload("res://scripts/display.gd")
const SETTINGS_PATH: String = "user://settings.json"
const STEPS: int = 12
var checks: int = 0
var failures: int = 0
var app: Node


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(60.0).timeout.connect(func() -> void:
        push_error("touch scroll watchdog")
        quit(1))
    call_deferred("_run")


func _clear() -> void:
    Progress.clear_all()
    DailyBoard.clear_all()
    Display.clear_saved()
    for path in [Journey.FILE_PATH, SETTINGS_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


## A phone sends each touch twice: as a touch, and as the mouse event Godot makes from it.
func _finger(at: Vector2, pressed: bool) -> void:
    var touch := InputEventScreenTouch.new()
    touch.position = at
    touch.pressed = pressed
    root.push_input(touch, true)
    var click := InputEventMouseButton.new()
    click.device = InputEvent.DEVICE_ID_EMULATION
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = pressed
    click.position = at
    click.global_position = at
    root.push_input(click, true)


func _slide(from: Vector2, to: Vector2) -> void:
    var drag := InputEventScreenDrag.new()
    drag.position = to
    drag.relative = to - from
    root.push_input(drag, true)
    var move := InputEventMouseMotion.new()
    move.device = InputEvent.DEVICE_ID_EMULATION
    move.position = to
    move.global_position = to
    move.relative = to - from
    move.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(move, true)


func _swipe(from: Vector2, by: Vector2) -> void:
    _finger(from, true)
    await process_frame
    var last: Vector2 = from
    for i in range(1, STEPS + 1):
        var next: Vector2 = from + by * float(i) / float(STEPS)
        _slide(last, next)
        last = next
        await process_frame
    _finger(last, false)
    await process_frame


func _centre(control: Control) -> Vector2:
    return control.get_global_rect().get_center()


func _buttons(node: Node, out: Array = []) -> Array:
    for child in node.get_children():
        if child is BaseButton:
            out.append(child)
        _buttons(child, out)
    return out


func _all_pass(scroll: ScrollContainer, where: String) -> void:
    var found: Array = _buttons(scroll)
    expect(found.size() > 0, where + " has buttons")
    for button in found:
        expect(button.mouse_filter == Control.MOUSE_FILTER_PASS,
            "%s: '%s' lets the page scroll" % [where, button.get("text")])
    expect(scroll.scroll_deadzone > 0, where + " forgives a shaky tap")


func _run() -> void:
    _clear()
    # Pages follow a finger only on a touchscreen, and a headless run has none without this.
    Input.emulate_touch_from_mouse = true
    expect(DisplayServer.is_touchscreen_available(), "the test runs as on a touchscreen")
    root.size = Vector2i(390, 667)
    app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _frames(6)
    await _check_journey()
    await _check_languages()
    await _check_other_pages()
    app.queue_free()
    await _frames(2)
    _clear()
    print("touch scroll: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _check_journey() -> void:
    var page: ScrollContainer = app.journey_view
    _all_pass(page, "journey")


func _check_languages() -> void:
    app._open_languages()
    await _frames(4)
    var list: Node = app.language_list
    var page: ScrollContainer = list._scroll
    _all_pass(page, "languages")
    page.scroll_vertical = 0
    await _frames(2)
    var button: Button = list.buttons["da"]
    var before: String = TranslationServer.get_locale()
    await _swipe(_centre(button), Vector2(0, -200))
    expect(page.scroll_vertical > 100, "a swipe from a language name scrolls the list")
    expect(list.visible and TranslationServer.get_locale() == before, "a swipe does not choose a language")
    await _frames(30)
    page.scroll_vertical = 0
    await _frames(2)
    await _swipe(_centre(button), Vector2(0, -3))
    await _frames(4)
    expect(TranslationServer.get_locale().begins_with("da"), "a tap that moves a little still chooses")


func _check_other_pages() -> void:
    await _frames(4)
    _all_pass(app.journey_view, "journey after a language change")
    for page in app.find_children("*", "ScrollContainer", true, false):
        if not _buttons(page).is_empty():
            _all_pass(page, "page " + str(page.get_path()))
