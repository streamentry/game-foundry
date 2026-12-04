extends SceneTree
## Odd Bloom describe: the sentence that names the difference, the value words, the
## screen-reader card words, and the real scene's wording on a wrong and a right choice.
const Factory = preload("res://scripts/pattern_factory.gd")
const Practice = preload("res://scripts/practice.gd")
const Describe = preload("res://scripts/describe.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(90.0)
    watchdog.timeout.connect(func() -> void:
        push_error("describe test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## The board's odd feature is the one field where the odd card differs from a usual card,
## and the sentence names that flower and both values.
func _check_board(board: Dictionary, label: String) -> void:
    var cards: Array = board["cards"]
    var answer: int = int(board["answer"])
    var other: int = 0 if answer != 0 else 1
    var differing: Array = []
    for field in Factory.FIELDS:
        if cards[answer].get(field) != cards[other].get(field):
            differing.append(field)
    expect(differing.size() == 1, "%s: exactly one feature differs" % label)
    expect(Factory.valid(board), "%s: the board is valid" % label)
    var usual_all_same: bool = true
    for i in range(cards.size()):
        if i != answer and cards[i] != cards[other]:
            usual_all_same = false
    expect(usual_all_same, "%s: every other flower is identical" % label)
    var found: Dictionary = Describe.difference(board)
    expect(differing.size() == 1 and found["field"] == differing[0],
        "%s: the named feature is the one that differs" % label)
    if differing.size() != 1:
        return
    var field: String = differing[0]
    var odd: int = int(cards[answer][field])
    var usual: int = int(cards[other][field])
    expect(int(found["odd"]) == odd and int(found["usual"]) == usual,
        "%s: the odd and usual values match the cards" % label)
    var text: String = str(found["text"])
    expect(text.contains(str(answer + 1)), "%s: the sentence names the flower" % label)
    expect(text.contains(Describe.value_text(field, odd)), "%s: the sentence names the odd value" % label)
    expect(text.contains(Describe.value_text(field, usual)), "%s: the sentence names the usual value" % label)


func _run() -> void:
    _clean()
    # Pure: every journey board and every practice round names its one difference.
    for index in range(Factory.COUNT):
        _check_board(Factory.make(index), "journey board %d" % (index + 1))
    for index in range(300):
        _check_board(Practice.round_for(index), "practice round %d" % (index + 1))

    # Pure: exact value words.
    expect(Describe.value_text("leaves", 1) == "1 leaf", "one leaf reads '1 leaf'")
    expect(Describe.value_text("leaves", 0) == "no leaves", "no leaves reads 'no leaves'")
    expect(Describe.value_text("leaves", 3) == "3 leaves", "three leaves reads '3 leaves'")
    expect(Describe.value_text("rings", 2) == "two rings", "two rings reads 'two rings'")
    expect(Describe.value_text("rings", 1) == "one ring", "one ring reads 'one ring'")
    expect(Describe.value_text("mark", 1) == "a cross centre", "cross mark reads 'a cross centre'")
    expect(Describe.value_text("mark", 0) == "a dot centre", "dot mark reads 'a dot centre'")
    expect(Describe.value_text("style", 0) == "round petals", "round style reads 'round petals'")
    expect(Describe.value_text("style", 1) == "pointed petals", "pointed style reads 'pointed petals'")
    expect(Describe.value_text("petals", 6) == "6 petals", "six petals reads '6 petals'")

    # Pure: card words for one flower.
    var motif: Dictionary = {"petals": 6, "rings": 2, "leaves": 1, "style": 0, "mark": 0}
    expect(Describe.card_words(motif) == "6 round petals, two rings, 1 leaf, a dot centre",
        "card words read in order")
    var pointed: Dictionary = {"petals": 4, "rings": 1, "leaves": 0, "style": 1, "mark": 1}
    expect(Describe.card_words(pointed) == "4 pointed petals, one ring, no leaves, a cross centre",
        "pointed flower reads its own words")

    # Pure: the odd flower always sounds different from the others.
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var cards: Array = board["cards"]
        var answer: int = int(board["answer"])
        var other: int = 0 if answer != 0 else 1
        expect(Describe.card_words(cards[answer]) != Describe.card_words(cards[other]),
            "journey board %d: the odd flower sounds different" % (index + 1))

    # Scene: the journey opens on board 1 with words on every card; a wrong pick names its
    # flower, and the right one says what differs.
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["round"] == 0, "scene opens on board 1")
    for i in range(app.cards.size()):
        expect(app.cards[i].accessibility_description == Describe.card_words(app.board["cards"][i]),
            "card %d has its words for screen readers" % (i + 1))
    var answer: int = int(app.board["answer"])
    var wrong: int = (answer + 1) % int(app.board["count"])
    app._choose(wrong)
    expect(app.status.text.contains("Flower %d matches the others" % (wrong + 1)),
        "a wrong pick names its flower: " + app.status.text)
    app._choose(answer)
    expect(app.status.text.contains(str(Describe.difference(app.board)["text"])),
        "the solve message says what differs: " + app.status.text)

    app.queue_free()
    await process_frame
    _clean()
    print("Odd Bloom describe: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
