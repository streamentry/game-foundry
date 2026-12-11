extends SceneTree
## Pure stress run over Rules only: 1,000 seeded actions (expose, slide, undo)
## with a separate undo stack. After every undo the board must equal the snapshot
## it returns to, and after every action the state must be valid and its over
## flag must match is_game_over().
const Rules = preload("res://scripts/rules.gd")

const SEED: int = 4242
const ACTIONS: int = 1000

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var code: int = _run()
    quit(code)


func _run() -> int:
    var rng := RandomNumberGenerator.new()
    rng.seed = SEED
    var state: Dictionary = Rules.new_game(SEED)
    var stack: Array = []
    var exposes: int = 0
    var slides: int = 0
    var undos: int = 0
    var empty_undos: int = 0
    var refused: int = 0
    var restarts: int = 0
    for step in range(ACTIONS):
        if bool(state["over"]) and (stack.is_empty() or rng.randi_range(0, 1) == 0):
            state = Rules.new_game(rng.randi())
            stack.clear()
            restarts += 1
        var choice: int = rng.randi_range(0, 2)
        if choice == 2:
            if stack.is_empty():
                var core_before: Dictionary = Rules.persistable(state)
                state = Rules.undo(state)
                expect(Rules.persistable(state) == core_before, "step %d: undo with no history changes nothing" % step)
                empty_undos += 1
            else:
                var entry: Dictionary = stack.pop_back()
                state = Rules.undo(state)
                expect(Rules.persistable(state) == entry["core"], "step %d: undo restores the snapshot board" % step)
                expect(bool(state["over"]) == bool(entry["over"]), "step %d: undo restores the over flag" % step)
                expect((state["history"] as Array).size() == stack.size(), "step %d: game history matches the stack" % step)
                undos += 1
        elif choice == 0 and not Rules.matches(state).is_empty():
            var matches: Array = Rules.matches(state)
            var cell: int = int(matches[rng.randi_range(0, matches.size() - 1)])
            stack.push_back({"core": Rules.persistable(state), "over": bool(state["over"])})
            state = Rules.expose(state, cell)
            expect(bool(state["changed"]), "step %d: an expose on a ready pair changes the board" % step)
            exposes += 1
        else:
            var direction: String = Rules.DIRECTIONS[rng.randi_range(0, Rules.DIRECTIONS.size() - 1)]
            var next: Dictionary = Rules.apply_move(state, direction)
            if bool(next["changed"]):
                stack.push_back({"core": Rules.persistable(state), "over": bool(state["over"])})
                state = next
                slides += 1
            else:
                refused += 1
        expect(Rules.valid_state(state), "step %d: the state is valid after the action" % step)
        expect(bool(state["over"]) == Rules.is_game_over(state), "step %d: the over flag matches the board" % step)

    print("Undo stress: %d actions, %d exposes, %d slides, %d undos, %d empty undos, %d refused, %d restarts"
        % [ACTIONS, exposes, slides, undos, empty_undos, refused, restarts])
    print("Undo stress: %d checks, %d failures" % [checks, failures])
    return 0 if failures == 0 else 1
