extends SceneTree
## Hint logic checks: hand-built states, purity, determinism and a hint-driven
## policy over the same 200 seeds as test_greedy_sim.gd.
const Rules = preload("res://scripts/rules.gd")
const Hint = preload("res://scripts/hint.gd")

const GAMES: int = 200
const ACTION_CAP: int = 2000
const RANDOM_MEDIAN_MOVES: float = 29.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func zeros() -> Array:
    var out: Array = []
    for _i in range(Rules.CELLS):
        out.append(0)
    return out


## Hand-built state: a_cells and b_cells map cell index to tier.
func make_state(a_cells: Dictionary, b_cells: Dictionary, next_frame: int = 0) -> Dictionary:
    var state: Dictionary = Rules.new_game(1)
    var a: Array = zeros()
    var b: Array = zeros()
    for k in a_cells:
        a[k] = a_cells[k]
    for k in b_cells:
        b[k] = b_cells[k]
    state["a"] = a
    state["b"] = b
    state["next_frame"] = next_frame
    state["over"] = Rules.is_game_over(state)
    state["history"] = []
    return state


func highest_tier(state: Dictionary) -> int:
    var best: int = 0
    for v in state["a"] + state["b"]:
        best = maxi(best, int(v))
    return best


func median(values: Array) -> float:
    var ordered: Array = values.duplicate()
    ordered.sort()
    var n: int = ordered.size()
    if n % 2 == 1:
        return float(ordered[n / 2])
    return (float(ordered[n / 2 - 1]) + float(ordered[n / 2])) / 2.0


func test_expose_single_pair() -> void:
    var state: Dictionary = make_state({5: 2}, {5: 2})
    var hint: Dictionary = Hint.suggest(state)
    expect(String(hint.get("kind", "")) == "expose", "single pair suggests expose")
    expect(int(hint.get("cell", -1)) == 5, "single pair suggests cell 5")
    expect(String(hint.get("text", "")).find("row 2, column 2") >= 0, "expose text gives 1-based row and column")
    expect(String(hint.get("text", "")).find("Glint") >= 0, "expose text names the held tier (2 = Glint)")


func test_expose_prefers_higher_tier() -> void:
    var state: Dictionary = make_state({0: 1, 10: 3}, {0: 1, 10: 3})
    var hint: Dictionary = Hint.suggest(state)
    expect(String(hint.get("kind", "")) == "expose", "two pairs suggest expose")
    expect(int(hint.get("cell", -1)) == 10, "two pairs pick the tier-3 cell")


func test_swipe_lines_up_pair() -> void:
    # Only a left slide makes A and B agree (both hold tier 2 at cell 0).
    var state: Dictionary = make_state({1: 2}, {0: 2})
    var hint: Dictionary = Hint.suggest(state)
    expect(String(hint.get("kind", "")) == "swipe", "no pair yet: suggests a swipe")
    expect(String(hint.get("direction", "")) == "left", "left slide lines up the pair")
    expect(String(hint.get("text", "")).find("1 pair") >= 0, "swipe text reports 1 pair")


func test_over_returns_empty() -> void:
    var state: Dictionary = make_state({1: 2}, {0: 2})
    state["over"] = true
    expect(Hint.suggest(state).is_empty(), "over state returns {}")


func test_suggest_is_pure() -> void:
    var state: Dictionary = make_state({1: 2, 6: 1}, {0: 2, 6: 1})
    var before: Dictionary = state.duplicate(true)
    Hint.suggest(state)
    expect(state == before, "suggest does not mutate its input")


func test_suggest_is_deterministic() -> void:
    var state: Dictionary = Rules.new_game(42)
    var first: Dictionary = Hint.suggest(state)
    var second: Dictionary = Hint.suggest(state)
    expect(first == second, "same state gives identical suggestion")


func play_hint(seed_value: int) -> Dictionary:
    var label: String = "hint game %d" % seed_value
    var state: Dictionary = Rules.new_game(seed_value)
    var actions: int = 0
    var peak: int = highest_tier(state)
    while not bool(state["over"]) and actions < ACTION_CAP:
        var hint: Dictionary = Hint.suggest(state)
        if hint.is_empty():
            expect(Rules.is_game_over(state), label + ": empty hint only when over")
            break
        var nxt: Dictionary = Hint.apply(state, hint)
        expect(bool(nxt["changed"]), label + ": suggestion is legal")
        expect(Rules.valid_state(nxt), label + ": state stays valid")
        if not bool(nxt["changed"]):
            break
        state = nxt
        actions += 1
        peak = maxi(peak, highest_tier(state))
    return {"moves": int(state["moves"]), "tier": peak}


func _initialize() -> void:
    test_expose_single_pair()
    test_expose_prefers_higher_tier()
    test_swipe_lines_up_pair()
    test_over_returns_empty()
    test_suggest_is_pure()
    test_suggest_is_deterministic()

    var moves: Array = []
    var tiers: Array = []
    for seed_value in range(1, GAMES + 1):
        var result: Dictionary = play_hint(seed_value)
        moves.append(int(result["moves"]))
        tiers.append(int(result["tier"]))
    var median_moves: float = median(moves)
    var median_tier: float = median(tiers)
    print("Hint policy median moves %.1f" % median_moves)
    print("Hint policy median best tier %.1f" % median_tier)
    expect(median_moves > RANDOM_MEDIAN_MOVES, "hint policy median moves beats random median 29.0")

    print("HintTest: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
