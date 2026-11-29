extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd.
## Measurement only: this script never changes game rules.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real rules,
## so it can see the seeded spawn that follows each candidate action.
const Rules = preload("res://scripts/rules.gd")

const GAMES: int = 200
const MOVE_CAP: int = 2000
const ACTION_CAP: int = 2000
const GAME_OVER_PENALTY: int = 1000
const SWIPE_TIE_ORDER: Array = ["up", "left", "right", "down"]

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


func empty_cells(state: Dictionary) -> int:
    return Rules.CELLS * 2 - tiles(state)


func highest_tier(state: Dictionary) -> int:
    var best: int = 0
    for v in state["a"] + state["b"]:
        best = maxi(best, int(v))
    return best


## One-ply score of a candidate result (higher is better).
func score_result(before: Dictionary, after: Dictionary) -> int:
    var s: int = int(after["score"]) - int(before["score"])
    s += 10 * empty_cells(after)
    s += 25 * Rules.matches(after).size()
    s += 2 * highest_tier(after)
    if bool(after["over"]):
        s -= GAME_OVER_PENALTY
    return s


## Best changing action by greedy score, or {} when no action changes the board.
## Candidates are exposes (ascending cell) then swipes (up, left, right, down);
## the strict > comparison keeps the earliest candidate on ties.
func greedy_action(state: Dictionary) -> Dictionary:
    var candidates: Array = []
    for cell in Rules.matches(state):
        candidates.append(Rules.expose(state, int(cell)))
    for direction in SWIPE_TIE_ORDER:
        candidates.append(Rules.apply_move(state, direction))
    var best: Dictionary = {}
    var best_score: int = 0
    for result in candidates:
        if not bool(result["changed"]):
            continue
        var s: int = score_result(state, result)
        if best.is_empty() or s > best_score:
            best = result
            best_score = s
    return best


## Validity and invariant checks shared by both policies.
func check_step(before: Dictionary, after: Dictionary, label: String) -> void:
    expect(bool(after["changed"]), label + ": an action changes the state")
    expect(Rules.valid_state(after), label + ": state stays valid after every action")
    expect(bool(after["over"]) == Rules.is_game_over(after), label + ": over flag matches the rules")
    if int(after["moves"]) > int(before["moves"]):
        var gained: int = tiles(after) - tiles(before)
        expect(gained == 0 or gained == 1, label + ": a swipe adds at most one tile")
    else:
        var lost: int = tiles(before) - tiles(after)
        expect(lost == 1 or lost == 2, label + ": expose removes one or two tiles")


func outcome(state: Dictionary, peak: int) -> Dictionary:
    return {
        "moves": int(state["moves"]), "score": int(state["score"]),
        "tier": peak, "capped": not bool(state["over"]),
    }


func play_greedy(seed_value: int) -> Dictionary:
    var label: String = "greedy game %d" % seed_value
    var state: Dictionary = Rules.new_game(seed_value)
    expect(Rules.valid_state(state), label + " starts valid")
    var actions: int = 0
    var peak: int = highest_tier(state)
    while not bool(state["over"]) and actions < ACTION_CAP:
        var nxt: Dictionary = greedy_action(state)
        if nxt.is_empty():
            expect(Rules.is_game_over(state), label + ": no changing action means game over")
            break
        check_step(state, nxt, label)
        state = nxt
        actions += 1
        peak = maxi(peak, highest_tier(state))
    return outcome(state, peak)


## Same policy as test_sim.gd: random expose if any pair, else a random changing
## swipe. The swipe order is shuffled with the seeded policy RNG (test_sim uses the
## unseeded global RNG, so its numbers are not reproducible run to run).
func play_random(seed_value: int) -> Dictionary:
    var label: String = "random game %d" % seed_value
    var policy := RandomNumberGenerator.new()
    policy.seed = seed_value
    var state: Dictionary = Rules.new_game(seed_value)
    expect(Rules.valid_state(state), label + " starts valid")
    var peak: int = highest_tier(state)
    var guard: int = 0
    while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and guard < MOVE_CAP * 10:
        guard += 1
        var pairs: Array = Rules.matches(state)
        var nxt: Dictionary = {}
        if not pairs.is_empty():
            nxt = Rules.expose(state, int(pairs[policy.randi() % pairs.size()]))
        else:
            var order: Array = Rules.DIRECTIONS.duplicate()
            for i in range(order.size() - 1, 0, -1):
                var j: int = policy.randi() % (i + 1)
                var tmp: Variant = order[i]
                order[i] = order[j]
                order[j] = tmp
            for direction in order:
                var candidate: Dictionary = Rules.apply_move(state, direction)
                if bool(candidate["changed"]):
                    nxt = candidate
                    break
            if nxt.is_empty():
                expect(Rules.is_game_over(state), label + ": no changing swipe means game over")
                break
        check_step(state, nxt, label)
        state = nxt
        peak = maxi(peak, highest_tier(state))
    return outcome(state, peak)


func summarize(label: String, rows: Array) -> void:
    var moves: Array = []
    var scores: Array = []
    var tiers: Array = []
    var mean: float = 0.0
    var capped: int = 0
    for row in rows:
        moves.append(int(row["moves"]))
        scores.append(int(row["score"]))
        tiers.append(int(row["tier"]))
        mean += float(row["moves"])
        if bool(row["capped"]):
            capped += 1
    moves.sort()
    scores.sort()
    tiers.sort()
    mean /= float(rows.size())
    var mid: int = rows.size() / 2
    print("%s: median moves %.1f, mean %.1f, min %d, max %d, median score %d, median best tier %d, capped %d" % [
        label, float(moves[mid]), mean, moves[0], moves[moves.size() - 1],
        scores[mid], tiers[mid], capped,
    ])


func _initialize() -> void:
    var started: int = Time.get_ticks_msec()
    print("Note: the greedy policy is optimistic; its look-ahead sees the seeded spawn after each candidate action.")
    var greedy_rows: Array = []
    var random_rows: Array = []
    for seed_value in range(1, GAMES + 1):
        greedy_rows.append(play_greedy(seed_value))
        random_rows.append(play_random(seed_value))
    summarize("Greedy", greedy_rows)
    summarize("Random", random_rows)
    print("GreedySim: %d checks, %d failures" % [checks, failures])
    print("GreedySim run time: %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
    quit(0 if failures == 0 else 1)
