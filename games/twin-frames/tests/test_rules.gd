extends SceneTree
## Covers every Twin Frames rule in docs/ideas/merge-grid-variants-2026-11-29.md §3.2.
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func zeros() -> Array:
    var out: Array = []
    for _i in range(16):
        out.append(0)
    return out


## Blank game with chosen tiles: a_cells/b_cells are {index: tier}.
func board(a_cells: Dictionary, b_cells: Dictionary) -> Dictionary:
    var state: Dictionary = Rules.new_game(1)
    var a: Array = zeros()
    var b: Array = zeros()
    for k in a_cells:
        a[k] = a_cells[k]
    for k in b_cells:
        b[k] = b_cells[k]
    state["a"] = a
    state["b"] = b
    state["over"] = Rules.is_game_over(state)
    state["history"] = []
    return state


func count_tiles(cells: Array) -> int:
    var n: int = 0
    for v in cells:
        if int(v) > 0:
            n += 1
    return n


func is_json_safe(value: Variant) -> bool:
    match typeof(value):
        TYPE_INT, TYPE_BOOL, TYPE_STRING:
            return true
        TYPE_ARRAY:
            for v in value:
                if not is_json_safe(v):
                    return false
            return true
        TYPE_DICTIONARY:
            for k in value:
                if not is_json_safe(value[k]):
                    return false
            return true
    return false


func _initialize() -> void:
    # --- Determinism and new game -------------------------------------------
    var g1: Dictionary = Rules.new_game(42)
    var g2: Dictionary = Rules.new_game(42)
    var g3: Dictionary = Rules.new_game(43)
    expect(g1 == g2, "same seed gives identical game")
    expect(g1 != g3, "different seed gives a different game")
    expect(count_tiles(g1["a"]) + count_tiles(g1["b"]) == 4, "new game starts with four spawned tiles")
    expect(int(g1["next_frame"]) == 0, "after four starter spawns the next spawn goes to A")
    expect(int(g1["moves"]) == 0 and int(g1["score"]) == 0, "new game has no moves and no score")
    expect(not bool(g1["changed"]), "new game is not a changed move")
    expect(Rules.valid_state(g1), "new game state is valid")
    expect(is_json_safe(g1), "state is JSON-safe (int, bool, array, dict only)")
    expect(Rules.new_game(0)["rng"] != 0, "zero seed still gives a non-zero rng")
    expect(Rules.new_game(-5)["rng"] > 0, "negative seed is masked to a positive rng")

    # --- Slide: pure compaction, both frames together, no merges -------------
    var left_row: Array = zeros()
    left_row[1] = 2
    left_row[3] = 2
    var slid: Array = Rules.slide_frame(left_row, "left")
    expect(slid[0] == 2 and slid[1] == 2 and slid[2] == 0, "equal tiles in one frame do not merge when sliding left")
    expect(Rules.slide_frame(slid, "left") == slid, "a slid frame is stable under the same swipe")
    var col: Array = zeros()
    col[4] = 1
    col[12] = 3
    var up: Array = Rules.slide_frame(col, "up")
    expect(up[0] == 1 and up[4] == 3 and up[8] == 0, "up compacts each column to the top")
    var down: Array = Rules.slide_frame(col, "down")
    expect(down[12] == 3 and down[8] == 1 and down[4] == 0, "down compacts each column to the bottom")
    var right: Array = Rules.slide_frame(left_row, "right")
    expect(right[2] == 2 and right[3] == 2 and right[0] == 0, "right compacts to the trailing edge")

    var base: Dictionary = board({1: 1, 3: 2}, {0: 2, 12: 1})
    var moved: Dictionary = Rules.apply_move(base, "left")
    expect(bool(moved["changed"]), "left changes a board where tiles can compact")
    expect(int(moved["moves"]) == 1, "a changing swipe counts one move")
    var expected_a: Array = Rules.slide_frame(base["a"], "left")
    var expected_b: Array = Rules.slide_frame(base["b"], "left")
    var diff_a: int = 0
    var diff_b: int = 0
    for i in range(16):
        if int(moved["a"][i]) != int(expected_a[i]):
            diff_a += 1
        if int(moved["b"][i]) != int(expected_b[i]):
            diff_b += 1
    expect(diff_a <= 1 and diff_b <= 1, "both frames slide the same way; at most one spawn differs")
    expect(diff_a + diff_b == 1, "exactly one new tile appears per changing swipe")

    # Same-frame equal tiles bump and never merge through apply_move.
    var bump: Dictionary = board({0: 2, 1: 2}, {15: 1})
    var bumped: Dictionary = Rules.apply_move(bump, "left")
    expect(int(bumped["a"][0]) == 2 and int(bumped["a"][1]) == 2, "two equal tiles in a frame do not merge (bump)")
    expect(int(bumped["a"][0]) == 2 and int(bumped["a"][1]) == 2 and not (bumped["a"] as Array).has(3), "bumped frame never gains a merged tier 3")
    expect(int(bumped["score"]) == 0, "bumping scores nothing")

    # --- Expose: only equal tiers at the same coordinate --------------------
    var mismatch: Dictionary = board({5: 2}, {5: 3})
    expect(not Rules.can_expose(mismatch, 5), "different tiers at the same cell cannot expose")
    expect(not bool(Rules.expose(mismatch, 5)["changed"]), "mismatched expose changes nothing")
    var diagonal: Dictionary = board({5: 2}, {10: 2})
    expect(not Rules.can_expose(diagonal, 5) and not Rules.can_expose(diagonal, 10), "equal tiers at different coordinates do not expose")
    var top_tier: Dictionary = board({3: 8}, {3: 8})
    expect(not Rules.can_expose(top_tier, 3), "tier 8 pair cannot expose past Supernova")
    expect(Rules.matches(board({3: 1, 7: 4}, {3: 1, 8: 4})) == [3], "matches lists only the aligned equal pair")

    # Stronger frame A (sums tie -> A): A climbs, B loses cell and neighbour.
    var tie: Dictionary = board({5: 3, 1: 2, 6: 1, 9: 1, 4: 3}, {5: 3, 1: 2, 6: 1, 9: 1, 4: 3})
    tie["a"][7] = 0
    tie["b"][7] = 0
    var tie_out: Dictionary = Rules.expose(tie, 5)
    expect(int(tie_out["a"][5]) == 4, "tie in totals: A is stronger and climbs to tier 4")
    expect(int(tie_out["b"][5]) == 0, "tie in totals: B loses the exposed tile")
    expect(int(tie_out["score"]) == 16, "expose scores the value of the new tile (2^4)")

    # Weaker frame: lowest orthogonal neighbour with N,E,S,W tie-break.
    # Cell 5 neighbours in B: N=1 (tier 2), E=6 (tier 1), S=9 (tier 1), W=4 (tier 3).
    # Lowest tier is 1 at E(6) and S(9): E comes first in N,E,S,W, so 6 goes.
    var weak_case: Dictionary = board({5: 3, 1: 4, 2: 4, 3: 4, 4: 4, 6: 4, 7: 4, 9: 4}, {5: 3, 1: 2, 6: 1, 9: 1, 4: 3})
    var weak_out: Dictionary = Rules.expose(weak_case, 5)
    expect(int(weak_out["a"][5]) == 4, "A has the larger total and climbs")
    expect(int(weak_out["b"][5]) == 0, "B loses the exposed cell")
    expect(int(weak_out["b"][6]) == 0, "B loses E (lowest tier, E before S in tie-break)")
    expect(int(weak_out["b"][9]) == 1 and int(weak_out["b"][1]) == 2 and int(weak_out["b"][4]) == 3, "B keeps every other neighbour")

    # B stronger: B climbs, A loses. All neighbours equal tier -> N removed.
    var b_strong: Dictionary = board({0: 1, 1: 1, 4: 1, 5: 2}, {5: 2, 1: 1, 4: 1, 6: 3, 9: 3, 2: 3})
    var b_out: Dictionary = Rules.expose(b_strong, 5)
    expect(int(b_out["b"][5]) == 3, "B has the larger total and climbs to tier 3")
    expect(int(b_out["a"][5]) == 0, "A loses the exposed cell")
    expect(int(b_out["a"][1]) == 0, "tie among equal neighbours removes N first")
    expect(int(b_out["a"][4]) == 1 and int(b_out["a"][0]) == 1, "A keeps non-chosen neighbours")

    # Corner: only E and S exist; no-neighbour case removes only the cell.
    var corner: Dictionary = board({0: 2, 1: 2}, {0: 2, 1: 1})
    var corner_out: Dictionary = Rules.expose(corner, 0)
    expect(int(corner_out["b"][1]) == 0, "corner expose removes the E neighbour when it is the only one")
    var lonely: Dictionary = board({10: 1}, {10: 1})
    var lonely_out: Dictionary = Rules.expose(lonely, 10)
    expect(count_tiles(lonely_out["a"]) == 1 and count_tiles(lonely_out["b"]) == 0, "no neighbour: only the cell is removed")

    # Expose costs no move and spawns nothing.
    var spawnless: Dictionary = board({5: 1}, {5: 1})
    var before_tiles: int = count_tiles(spawnless["a"]) + count_tiles(spawnless["b"])
    var exposed: Dictionary = Rules.expose(spawnless, 5)
    expect(int(exposed["moves"]) == int(spawnless["moves"]), "expose does not increase the move counter")
    expect(int(exposed["rng"]) == int(spawnless["rng"]), "expose does not touch the RNG")
    expect(count_tiles(exposed["a"]) + count_tiles(exposed["b"]) == before_tiles - 1, "expose spawns nothing (net -1 when no neighbour)")

    # --- Spawns alternate frames -----------------------------------------------
    var fresh: Dictionary = Rules.new_game(7)
    var a_before: int = count_tiles(fresh["a"])
    var b_before: int = count_tiles(fresh["b"])
    var first_move: Dictionary = fresh
    for d in ["left", "up", "right", "down"]:
        if not bool(first_move["changed"]):
            first_move = Rules.apply_move(fresh, d)
    expect(bool(first_move["changed"]), "a fresh game accepts at least one changing swipe")
    expect(int(first_move["next_frame"]) == 1, "after one changing swipe the next spawn goes to B")
    expect(count_tiles(first_move["a"]) + count_tiles(first_move["b"]) == a_before + b_before + 1, "one changing swipe adds one tile")

    # Frame A is full (nothing in A moves): spawn overflows into B.
    var a_full: Array = []
    for _i in range(16):
        a_full.append(1)
    var overflow: Dictionary = board({}, {0: 1, 2: 1})
    overflow["a"] = a_full
    overflow["b"] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    overflow["b"][3] = 2
    overflow["next_frame"] = 0
    overflow["over"] = false
    var overflowed: Dictionary = Rules.apply_move(overflow, "left")
    expect(bool(overflowed["changed"]), "B can still slide while A is full")
    expect(count_tiles(overflowed["a"]) == 16, "full frame A stays full")
    expect(count_tiles(overflowed["b"]) == 2, "spawn overflows into B when A is full")

    # --- Spawn odds (about 90% tier 1, 10% tier 2) ----------------------------
    var tier2: int = 0
    var total: int = 0
    for seed_value in range(1, 401):
        var game: Dictionary = Rules.new_game(seed_value * 7919)
        for v in game["a"] + game["b"]:
            if int(v) > 0:
                total += 1
                if int(v) == 2:
                    tier2 += 1
    var share: float = float(tier2) / float(maxi(total, 1))
    expect(total == 1600 and share > 0.05 and share < 0.15, "starter spawns are about 10%% tier 2 (got %.3f of %d)" % [share, total])

    # --- No-change swipe spawns nothing -------------------------------------
    var packed: Dictionary = board({0: 1}, {0: 2})
    var noop: Dictionary = Rules.apply_move(packed, "left")
    expect(not bool(noop["changed"]), "a swipe that moves nothing reports changed=false")
    expect(noop["a"] == packed["a"] and noop["b"] == packed["b"], "no-change swipe leaves both frames identical")
    expect(int(noop["rng"]) == int(packed["rng"]) and int(noop["moves"]) == 0, "no-change swipe leaves rng and moves untouched")
    expect(Rules.apply_move(packed, "sideways")["changed"] == false, "an unknown direction is ignored")

    # --- Game over ----------------------------------------------------------
    var full_a: Array = []
    var full_b: Array = []
    for i in range(16):
        full_a.append(1 if i % 2 == 0 else 2)
        full_b.append(2 if i % 2 == 0 else 1)
    var locked: Dictionary = Rules.new_game(3)
    locked["a"] = full_a
    locked["b"] = full_b
    locked["over"] = Rules.is_game_over(locked)
    expect(bool(locked["over"]), "full frames with no pair and no slide is game over")
    expect(Rules.apply_move(locked, "left")["changed"] == false, "a game-over state accepts no move")
    var one_pair: Dictionary = locked.duplicate(true)
    one_pair["b"][0] = 1
    expect(not Rules.is_game_over(one_pair), "one available pair means the game is not over")
    var one_gap: Dictionary = locked.duplicate(true)
    one_gap["a"][15] = 0
    expect(not Rules.is_game_over(one_gap), "a slide that still changes a frame means the game is not over")

    # --- Immutability ---------------------------------------------------------
    var source: Dictionary = board({1: 1, 3: 1}, {1: 1, 2: 2})
    var snapshot: Dictionary = source.duplicate(true)
    Rules.apply_move(source, "left")
    Rules.apply_move(source, "up")
    Rules.expose(source, 1)
    Rules.undo(source)
    expect(source == snapshot, "moves, expose and undo never mutate their input")

    # --- Determinism under identical moves -----------------------------------
    var run_one: Dictionary = Rules.new_game(99)
    var run_two: Dictionary = Rules.new_game(99)
    var dirs: Array = ["left", "up", "right", "down", "left", "up", "up", "left"]
    for d in dirs:
        run_one = Rules.apply_move(run_one, d)
        run_two = Rules.apply_move(run_two, d)
    expect(run_one == run_two, "same seed and same moves give identical states")

    # --- Undo restores the whole previous state, including rng --------------
    var start: Dictionary = Rules.new_game(5)
    var after: Dictionary = start
    for d in ["left", "up", "right", "down"]:
        if bool(Rules.apply_move(after, d)["changed"]):
            after = Rules.apply_move(after, d)
            break
    var back: Dictionary = Rules.undo(after)
    expect(back == start, "undo restores the exact previous state including rng and history")
    expect(Rules.apply_move(back, "left") == Rules.apply_move(start, "left"), "after undo, the same move spawns the same tile")
    var empty_undo: Dictionary = Rules.undo(start)
    expect(empty_undo["a"] == start["a"] and empty_undo["history"].is_empty(), "undo with empty history is a no-op")
    var exposed_state: Dictionary = board({5: 1}, {5: 1})
    var exp_back: Dictionary = Rules.undo(Rules.expose(exposed_state, 5))
    expect(exp_back["a"] == exposed_state["a"] and exp_back["b"] == exposed_state["b"], "undo reverses an expose")
    expect(is_json_safe(after), "a state with history stays JSON-safe")

    # --- Validation -----------------------------------------------------------
    var bad: Dictionary = Rules.new_game(1)
    bad["a"] = [1, 2]
    expect(not Rules.valid_state(bad), "short board rejected")
    bad = Rules.new_game(1)
    bad["a"][0] = 9
    expect(not Rules.valid_state(bad), "tier above 8 rejected")
    bad = Rules.new_game(1)
    bad["rng"] = 0
    expect(not Rules.valid_state(bad), "zero rng rejected")
    bad = Rules.new_game(1)
    bad["next_frame"] = 2
    expect(not Rules.valid_state(bad), "next_frame outside 0..1 rejected")
    expect(not Rules.valid_state("nope"), "non-dictionary rejected")
    expect(Rules.value_of(1) == 2 and Rules.value_of(8) == 256, "tile value is 2^tier")

    print("Rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
