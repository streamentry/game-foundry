extends SceneTree
## 200 seeded games with a simple policy: expose any ringed pair, else a random
## changing swipe. Every state is checked for validity and tile-count invariants.
const Rules = preload("res://scripts/rules.gd")

const GAMES: int = 200
const MOVE_CAP: int = 2000

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func tiles(state: Dictionary) -> int:
    var n: int = 0
    for v in state["a"] + state["b"]:
        if int(v) > 0:
            n += 1
    return n


func play(seed_value: int) -> int:
    var policy := RandomNumberGenerator.new()
    policy.seed = seed_value
    var state: Dictionary = Rules.new_game(seed_value)
    expect(Rules.valid_state(state), "game %d starts valid" % seed_value)
    var guard: int = 0
    while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and guard < MOVE_CAP * 10:
        guard += 1
        var before_tiles: int = tiles(state)
        var pairs: Array = Rules.matches(state)
        if not pairs.is_empty():
            var cell: int = int(pairs[policy.randi() % pairs.size()])
            state = Rules.expose(state, cell)
            expect(bool(state["changed"]), "game %d: a ringed pair always exposes" % seed_value)
            var lost: int = before_tiles - tiles(state)
            expect(lost == 1 or lost == 2, "game %d: expose removes one or two tiles" % seed_value)
        else:
            var order: Array = Rules.DIRECTIONS.duplicate()
            # Seeded Fisher-Yates so every run gives the same median.
            for i in range(order.size() - 1, 0, -1):
                var j: int = policy.randi() % (i + 1)
                var swap: Variant = order[i]
                order[i] = order[j]
                order[j] = swap
            var moved: Dictionary = {}
            for d in order:
                var candidate: Dictionary = Rules.apply_move(state, d)
                if bool(candidate["changed"]):
                    moved = candidate
                    break
            if moved.is_empty():
                expect(Rules.is_game_over(state), "game %d: no changing swipe and no pair means game over" % seed_value)
                break
            state = moved
            var gained: int = tiles(state) - before_tiles
            expect(gained == 0 or gained == 1, "game %d: a swipe adds at most one tile" % seed_value)
        expect(Rules.valid_state(state), "game %d: state stays valid after every action" % seed_value)
        expect(bool(state["over"]) == Rules.is_game_over(state), "game %d: over flag matches the rules" % seed_value)
    return int(state["moves"])


func _initialize() -> void:
    var lengths: Array = []
    for seed_value in range(1, GAMES + 1):
        lengths.append(play(seed_value))
    lengths.sort()
    var median: float = float(lengths[GAMES / 2])
    var mean: float = 0.0
    for n in lengths:
        mean += float(n)
    mean /= float(GAMES)
    print("Sim median moves: %.1f  mean: %.1f  min: %d  max: %d" % [median, mean, lengths[0], lengths[GAMES - 1]])
    print("Sim: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
