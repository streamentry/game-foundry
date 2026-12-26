extends RefCounted
## Real game states for captures and store pictures. Every state is reached through the game's own
## functions with made-up progress, and nothing here runs in normal play.

const BigFactory = preload("res://scripts/big_factory.gd")
const BigProgress = preload("res://scripts/big_progress.gd")
const BigRules = preload("res://scripts/big_rules.gd")


static func show(app: Control, mode: String) -> void:
    var parts := mode.split(":")   # "state" or "state:locale"
    if parts.size() > 1:
        app.language = parts[1]
        app._apply_language()
        app.rebuild()
    while app.go_back():
        pass
    if app._in_daily():
        app._leave_daily()
    if parts[0] != "launch":
        app._skip_coach()
    match parts[0]:
        "mid":
            _journey(app, 47, 2)
        "wrong":
            _journey(app, 47, 1)
            app._enter(9 if int(app.state["entries"][app.selected]) != 9 else 1)
        "hint":
            app._hint()
        "solved":
            _journey(app, 47, 4)
        "map":
            _journey(app, 26, 0)
            app._open_map()
        "map_big":
            _big(app, 7, 0)
            app._open_map()
        "big":
            _big(app, 11, 3)
        "big_six":
            _big(app, 43, 5)
        "big_hint":
            _big(app, 11, 3)
            app.big.hint()
        "big_wrong":
            _big(app, 43, 3)
            _break_one(app.big)
        "big_solved":
            _big(app, 43, 99)
        "large":
            app.Display.set_large_text(true)
            app.Display.set_high_contrast(true)
            _big(app, 7, 3)
            app._redraw_board()
        "help":
            app._open_help("journey")
        "help_big":
            _big(app, 11, 0)
            app._open_help("big")
        "menu":
            app._open_menu()
        "languages":
            app._open_languages()


## Journey board `index` with `filled` of its open stones carved.
static func _journey(app: Control, index: int, filled: int) -> void:
    app.state["unlocked"] = index + 1
    app.Progress.set_level(app.state, index)
    app._load_level()
    var answer: Array = app.Factory.reference_solution(index)
    for i in range(4):
        if filled > 0 and int(app.state["entries"][i]) == 0:
            app._select(i)
            app._enter(int(answer[i]))
            filled -= 1
    var next: int = app.state["entries"].find(0)
    if next >= 0:
        app._select(next)


## A big pyramid with its first `steps` sure steps done; the boards before it are solved.
static func _big(app: Control, board: int, steps: int) -> void:
    var saved: Dictionary = BigProgress.fresh()
    for before in range(board):
        saved = BigProgress.with_entries(saved, before, BigFactory.reference_solution(before))
    BigProgress.save(saved)
    app.big.open(board)
    for k in range(steps):
        var step: Dictionary = BigRules.next_step(app.big.level, app.big.entries)
        if step.is_empty():
            break
        app.big.select(int(step["cell"]))
        for digit in str(int(step["value"])):
            app.big.type_digit(int(digit))
    var next: Dictionary = BigRules.next_step(app.big.level, app.big.entries)
    if not next.is_empty():
        app.big.select(int(next["cell"]))


## Writes one number that is off by one, to show how a sum that does not work is marked.
static func _break_one(big: Control) -> void:
    var step: Dictionary = BigRules.next_step(big.level, big.entries)
    var value := int(step["value"]) + 1
    for digit in str(value):
        big.type_digit(int(digit))
