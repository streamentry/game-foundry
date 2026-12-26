extends SceneTree
## How the pages work together on the real scene: the map, big pyramids, the Menu, languages,
## Android's Back, today's board, and when the store may be asked to show its review prompt.
const Factory = preload("res://scripts/level_factory.gd")
const BigFactory = preload("res://scripts/big_factory.gd")
const BigProgress = preload("res://scripts/big_progress.gd")
const BigRules = preload("res://scripts/big_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")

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


func _start() -> Node:
    var app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    app.set_reduced_motion(true)
    return app


func _stop(app: Node) -> void:
    app.Look.clear_pages(app)
    app.queue_free()


func _solve(app: Node) -> void:
    var answer: Array = Factory.reference_solution(int(app.state["level"]))
    for i in range(4):
        app._set_entry(i, int(answer[i]))


func _run() -> void:
    _clean()
    root.size = Vector2i(414, 896)
    root.content_scale_size = root.size
    var app := _start()
    await process_frame
    await _map(app)
    await _big(app)
    await _back(app)
    await _languages(app)
    await _links(app)
    _stop(app)
    await process_frame
    await _saved()
    await _review()
    _clean()
    print("pages checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _map(app: Node) -> void:
    for i in 3:
        _solve(app)
        app._onward()
    expect(int(app.state["level"]) == 3, "three wins lead to puzzle 4")
    app._set_entry(app.selected, 5)
    app.map_button.pressed.emit()
    expect(app.quarry_map.visible and app.quarry_map.buttons_journey[2].icon != null and app.quarry_map.buttons_journey[3].icon == null, "the map marks three solved puzzles")
    expect(app.quarry_map.buttons_journey[4].disabled, "puzzle 5 is still locked")
    var before: Array = app.state["entries"].duplicate()
    app.quarry_map.buttons_journey[3].pressed.emit()
    expect(not app.quarry_map.visible and app.state["entries"] == before, "picking the puzzle in play keeps its stones")
    app.map_button.pressed.emit()
    app.quarry_map.buttons_journey[0].pressed.emit()
    expect(int(app.state["level"]) == 0 and int(app.state["unlocked"]) == 4, "an old puzzle opens and nothing is locked again")
    app.map_button.pressed.emit()
    app.quarry_map.today_button.pressed.emit()
    expect(app._in_daily() and not app.quarry_map.visible, "the map opens today's board")
    app.map_button.pressed.emit()
    app.quarry_map.buttons_journey[1].pressed.emit()
    expect(not app._in_daily() and int(app.state["level"]) == 1, "a journey puzzle picked during today's board leaves it")
    expect(int(Progress.load_saved()["level"]) == 1, "the picked puzzle is saved")
    await process_frame


func _big(app: Node) -> void:
    var journey: Dictionary = app.state.duplicate(true)
    app.map_button.pressed.emit()
    app.quarry_map.tab_big.pressed.emit()
    app.quarry_map.buttons_big[2].pressed.emit()
    expect(app.big.visible and app.big.board == 2, "the map opens big pyramid 3")
    var answer: Array = BigFactory.reference_solution(2)
    for i in range(answer.size()):
        if not app.big._clues.has(i):
            app.big.select(i)
            for digit in str(int(answer[i])):
                app.big.type_digit(int(digit))
    expect(app.big.is_solved() and BigProgress.is_solved(BigProgress.load_saved(), 2), "a finished big pyramid is saved")
    app.big._map.pressed.emit()
    expect(app.quarry_map.visible and app.quarry_map.section == "big" and app.quarry_map.buttons_big[2].icon != null, "the map opens on the big pyramids and marks it")
    app.quarry_map.close()
    app.big.close()
    expect(app.state == journey, "big pyramids never change the journey")
    await process_frame


func _back(app: Node) -> void:
    app._pick_big(0)
    app._open_map()
    app._open_help("big")
    var tops: Array = [app.help, app.quarry_map, app.big]
    for page in tops:
        expect(page.visible and app.go_back() and not page.visible, "Back closes the page on top")
    expect(not app.go_back(), "Back on the board is left to Android")
    app._open_menu()
    app._open_languages()
    expect(app.go_back() and app.menu.visible and app.go_back() and not app.menu.visible, "Back goes from Languages to the Menu to the board")
    await process_frame


func _languages(app: Node) -> void:
    app._pick_journey(1)
    app._restart()
    app._set_entry(app.selected, 3)
    var entries: Array = app.state["entries"].duplicate()
    for code in ["de", "en", ""]:
        app.set_language(code)
        await process_frame
        expect(app.state["entries"] == entries and app.history.size() == 1, "language \"%s\": the board and its undo step stay" % code)
        expect(app.menu.visible, "language \"%s\": the Menu is open again" % code)
        root.size = Vector2i(390, 844)   # a page that was freed must not answer this
        await process_frame
        root.size = Vector2i(414, 896)
        await process_frame
    app.set_language("en")
    app._undo()
    expect(app.state["entries"] != entries, "Undo still works after a change of language")
    app.menu.close()


func _links(app: Node) -> void:
    var opened: Array = []
    app.menu.open_url = func(address: String) -> void: opened.append(address)
    app.menu.open()
    for button in app.menu.find_children("*", "Button", true, false):
        if button.text in ["Privacy policy", "Help and contact"]:
            button.pressed.emit()
    expect(opened == ["https://runlumi.app/games/privacy/", "https://runlumi.app/games/number-pyramid/"], "the Menu links to the policy and to help")
    app.menu.close()
    await process_frame


func _saved() -> void:
    var app := _start()
    await process_frame
    expect(app.language == "en", "the chosen language is kept")
    _stop(app)
    await process_frame


## Asked only over a finished pyramid with nothing on top, after three finished ones on three days.
func _review() -> void:
    _clean()
    var app := _start()
    await process_frame
    var asked: Array = [0]
    app.review = Bridge.new("user://review_test.json", func() -> bool:
        asked[0] += 1
        return true)
    app.review.load_state()
    var today: int = Bridge.local_day_ordinal()
    app.review.record_completion(1, today - 2)
    app.review.record_completion(2, today - 1)
    app._ask_for_review()
    expect(asked[0] == 0, "no request over a board in play")
    _solve(app)
    expect(app.review.completions() == 3 and not app._review_rest.is_stopped(), "a win counts and starts the pause")
    app._open_menu()
    app._ask_for_review()
    expect(asked[0] == 0, "no request over the Menu")
    app.menu.close()
    app._ask_for_review()
    app._ask_for_review()
    expect(asked[0] == 1, "one request over a finished pyramid, never a second in this version (%d)" % asked[0])
    _stop(app)
    await process_frame
