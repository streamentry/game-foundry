extends SceneTree
## Odd Bloom has no Undo (QA checklist G4). Its equivalents, on the real scene and through
## each flower button's own tap signal, over 1,000 random rounds and taps:
##   - a wrong tap changes nothing except marking that flower as tried;
##   - Retry (replay) of a round restores its start exactly, after any taps.
## Both the journey and today's board are exercised. Session records (badges, the streak,
## hint counts) are not part of a round, so they are not compared.

const Factory = preload("res://scripts/pattern_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")

const ROUNDS := 1000
const MAX_TAPS := 4
const TODAY_CHANCE := 0.3

var checks: int = 0
var failures: int = 0
var wrong_taps: int = 0
var answer_taps: int = 0
var restores: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(150.0)
    watchdog.timeout.connect(func() -> void:
        push_error("undo fuzz watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Both sessions as the game keeps them, plus which one is on screen.
func _session(scene: Node) -> Dictionary:
    return {"journey": scene.state.duplicate(true), "daily": scene.daily_state.duplicate(true),
        "in_daily": scene.in_daily}


## Everything the player sees about the round, read from the real controls.
func _view(scene: Node) -> Dictionary:
    var cards: Array = []
    for card in scene.cards:
        cards.append([card.disabled, card.accessibility_name])
    return {
        "heading": scene.heading.text,
        "progress": scene.progress_label.text,
        "status": scene.status.text,
        "cards": cards,
        "prev": scene.prev_button.disabled,
        "next": scene.next_button.disabled,
        "retry": scene.retry_button.disabled,
        "hint": scene.hint_button.disabled,
        "daily_button": scene.daily_button.text,
    }


## A session as JSON with some keys removed, so two sessions can be compared.
func _without(session: Dictionary, keys: Array) -> String:
    var copy: Dictionary = session.duplicate(true)
    for key in keys:
        copy.erase(key)
    return JSON.stringify(copy)


func _tried(session: Dictionary) -> Array:
    return session.get("tried", []).duplicate()


func _choose_session(scene: Node, rng: RandomNumberGenerator) -> void:
    if rng.randf() < TODAY_CHANCE:
        if scene.in_daily:
            scene._toggle_daily()
        var before: String = _without(scene.state, [])
        scene._toggle_daily()
        expect(before == _without(scene.state, []), "entering today's board leaves the journey unchanged")
        expect(scene.board["answer"] == Factory.make(Daily.index_for(Daily.today(), Factory.COUNT))["answer"],
            "today's board on screen is the daily board")
    else:
        if scene.in_daily:
            scene._toggle_daily()
        Progress.set_round(scene.state, rng.randi_range(0, Factory.COUNT - 1))
        scene._load_round()


## One wrong tap: only that flower's tried mark may change, in the session on screen.
func _wrong_tap(scene: Node, index: int) -> void:
    var active: String = "daily" if scene.in_daily else "journey"
    var inactive: String = "journey" if scene.in_daily else "daily"
    var before: Dictionary = _session(scene)
    var view_before: Dictionary = _view(scene)
    var tried_before: Array = _tried(before[active])
    scene.cards[index].pressed.emit()
    var after: Dictionary = _session(scene)
    var view_after: Dictionary = _view(scene)
    wrong_taps += 1

    expect(_tried(after[active]) == tried_before + [index], "wrong tap %d marks only that flower" % (index + 1))
    expect(_without(after[active], ["tried"]) == _without(before[active], ["tried"]),
        "wrong tap changes nothing else in the %s session" % active)
    expect(_without(after[inactive], []) == _without(before[inactive], []),
        "wrong tap leaves the other session (%s) exactly as it was" % inactive)
    expect(after["in_daily"] == before["in_daily"], "wrong tap does not change which board is on screen")
    expect(not after[active]["solved"], "wrong tap does not solve the round")
    expect(view_after["prev"] == view_before["prev"] and view_after["next"] == view_before["next"]
        and view_after["hint"] == view_before["hint"] and view_after["daily_button"] == view_before["daily_button"],
        "wrong tap changes no navigation or hint control")

    var mismatched: Array = []
    for i in range(scene.cards.size()):
        if scene.cards[i].disabled != _tried(after[active]).has(i):
            mismatched.append(i)
    expect(mismatched.is_empty(), "every flower is disabled exactly when it has been tried (%s)" % str(mismatched))

    var saved: Dictionary = Progress.load_saved()
    expect(JSON.stringify(saved["tried"]) == JSON.stringify(scene.state["tried"]),
        "the saved journey tries match the journey on screen after a wrong tap")


## Taps the answer: the round is solved and every flower is locked.
func _answer_tap(scene: Node, answer: int) -> void:
    var active: String = "daily" if scene.in_daily else "journey"
    scene.cards[answer].pressed.emit()
    answer_taps += 1
    var play: Dictionary = scene.daily_state if scene.in_daily else scene.state
    expect(play["solved"] and _tried(play).back() == answer, "answer tap solves the %s round" % active)
    expect(scene.status.text.begins_with("You found it"), "solve message shows after the answer")
    var locked := true
    for card in scene.cards:
        locked = locked and card.disabled
    expect(locked, "every flower is locked once solved")


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    for n in range(ROUNDS):
        if n % 25 == 0:
            await process_frame
        _choose_session(scene, rng)

        # The start of a replay: Retry on the round as it is now.
        scene._restart()
        var start_session: Dictionary = _session(scene)
        var start_view: Dictionary = _view(scene)
        var taps: int = rng.randi_range(1, MAX_TAPS)
        for t in range(taps):
            var enabled: Array = []
            for i in range(scene.cards.size()):
                if not scene.cards[i].disabled:
                    enabled.append(i)
            if enabled.is_empty():
                break
            var pick: int = enabled[rng.randi_range(0, enabled.size() - 1)]
            if pick == int(scene.board["answer"]):
                _answer_tap(scene, pick)
                break
            _wrong_tap(scene, pick)

        # Retry restores the start exactly. Unlocks are progress, not part of the round.
        scene._restart()
        var after_session: Dictionary = _session(scene)
        expect(_without(after_session["journey"], ["unlocked"]) == _without(start_session["journey"], ["unlocked"]),
            "round %d: Retry restores the journey round" % (n + 1))
        expect(_without(after_session["daily"], ["unlocked"]) == _without(start_session["daily"], ["unlocked"]),
            "round %d: Retry restores today's board" % (n + 1))
        expect(after_session["in_daily"] == start_session["in_daily"], "round %d: Retry keeps the board on screen" % (n + 1))
        var after_view: Dictionary = _view(scene)
        var differs: Array = []
        for key in start_view:
            # Next depends on how far the journey has been unlocked, which progress keeps.
            if key == "next":
                continue
            if JSON.stringify(after_view[key]) != JSON.stringify(start_view[key]):
                differs.append(key)
        expect(differs.is_empty(), "round %d: Retry restores what the player sees (%s)" % [n + 1, ", ".join(differs)])
        restores += 1

    print("Odd Bloom undo fuzz: rounds=%d wrong taps=%d answer taps=%d restores=%d" % [
        ROUNDS, wrong_taps, answer_taps, restores])
    scene.queue_free()
    await process_frame
    _clean()
    print("Odd Bloom undo fuzz: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
