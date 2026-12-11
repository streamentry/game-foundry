extends SceneTree
## Covers scripts/events.gd: leader line, describe() branches, lookups, purity.
const Rules = preload("res://scripts/rules.gd")
const Events = preload("res://scripts/events.gd")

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


## Full state with chosen tiles: a_cells/b_cells are {index: tier}.
func make_state(a_cells: Dictionary, b_cells: Dictionary, score: int) -> Dictionary:
    var a: Array = zeros()
    var b: Array = zeros()
    for k in a_cells:
        a[k] = a_cells[k]
    for k in b_cells:
        b[k] = b_cells[k]
    return {
        "a": a, "b": b, "rng": 1, "score": score, "moves": 0,
        "next_frame": 0, "changed": false, "over": false, "history": [],
    }


func _initialize() -> void:
    # --- leader_line ----------------------------------------------------------
    var a_lead: Dictionary = make_state({0: 8, 1: 8, 2: 7}, {0: 8, 1: 8, 2: 3}, 0)
    expect(Events.leader_line(a_lead) == "A leads, 23 to 19.", "leader_line A leads")
    var b_lead: Dictionary = make_state({0: 5}, {0: 7, 1: 6}, 0)
    expect(Events.leader_line(b_lead) == "B leads, 13 to 5.", "leader_line B leads")
    var tied: Dictionary = make_state({0: 6}, {0: 6}, 0)
    expect(Events.leader_line(tied) == "Tied at 6. A wins ties.", "leader_line tie")
    expect(Events.leader_line(a_lead).length() < 30, "leader_line stays short")

    # --- top_tier -------------------------------------------------------------
    expect(Events.top_tier(make_state({}, {}, 0)) == 0, "top_tier of empty board is 0")
    expect(Events.top_tier(make_state({3: 2}, {9: 6}, 0)) == 6, "top_tier takes max over both frames")

    # --- exposed_cell ---------------------------------------------------------
    var ex_before: Dictionary = make_state({0: 2}, {0: 2}, 0)
    var ex_after: Dictionary = make_state({0: 3}, {}, 4)
    expect(Events.exposed_cell(ex_before, ex_after) == 0, "exposed_cell finds rising cell")
    expect(Events.exposed_cell(ex_before, ex_before) == -1, "exposed_cell -1 when nothing rose")
    var b_rise_before: Dictionary = make_state({}, {7: 1}, 0)
    var b_rise_after: Dictionary = make_state({}, {7: 2}, 0)
    expect(Events.exposed_cell(b_rise_before, b_rise_after) == 7, "exposed_cell sees B rising")

    # --- describe branch a: first tier ---------------------------------------
    var first_before: Dictionary = make_state({0: 3}, {0: 3}, 0)
    var first_after: Dictionary = make_state({0: 4}, {}, 8)
    expect(Events.describe(first_before, first_after, "expose", 0) == "First Halo this game.",
        "branch a names new top tier")

    # priority a beats c: expose creates new top tier and flips the leader
    expect(Events.leader_line(first_before) == "Tied at 3. A wins ties.", "priority fixture starts tied")
    expect(Events.describe(first_before, first_after, "expose", 0).begins_with("First"),
        "priority: first tier beats leader change")

    # --- describe branch b: new best score -----------------------------------
    var best_before: Dictionary = make_state({0: 2, 15: 5}, {0: 2}, 10)
    var best_after: Dictionary = make_state({0: 3, 15: 5}, {}, 20)
    expect(Events.describe(best_before, best_after, "expose", 15) == "New best score: 20.",
        "branch b new best score")
    expect(Events.describe(best_before, best_after, "expose", 0) != "New best score: 20.",
        "branch b needs best_before > 0")
    var already_best: Dictionary = make_state({0: 2, 15: 5}, {0: 2}, 16)
    var already_after: Dictionary = make_state({0: 3, 15: 5}, {}, 20)
    expect(Events.describe(already_best, already_after, "expose", 15) != "New best score: 20.",
        "branch b fires only once when crossing the best")

    # --- frame_title --------------------------------------------------------------
    expect(Events.frame_title(a_lead, 0) == "FRAME A    total 23    stronger", "frame_title A stronger")
    expect(Events.frame_title(a_lead, 1) == "FRAME B    total 19", "frame_title B weaker")
    expect(Events.frame_title(b_lead, 1).ends_with("stronger"), "frame_title B stronger")
    expect(Events.frame_title(tied, 0).ends_with("stronger") and not Events.frame_title(tied, 1).ends_with("stronger"), "tie: A is stronger")

    # --- describe branch c: leader change ------------------------------------
    var lead_before: Dictionary = make_state({0: 1}, {0: 4}, 0)
    var lead_after: Dictionary = make_state({0: 1, 1: 5}, {0: 4}, 0)
    expect(Events.describe(lead_before, lead_after, "move", 0) == "Frame A now leads, 6 to 4.",
        "branch c A takes lead")
    var tie_before: Dictionary = make_state({0: 3}, {0: 1}, 0)
    var tie_after: Dictionary = make_state({0: 3}, {0: 3}, 0)
    expect(Events.describe(tie_before, tie_after, "move", 0) == "The frames are tied at 3.",
        "branch c tie message")

    # --- describe branch d: exposed tier without other events ----------------
    var d_before: Dictionary = make_state({0: 2, 5: 6}, {0: 2}, 0)
    var d_after: Dictionary = make_state({0: 3, 5: 6}, {}, 8)
    expect(Events.describe(d_before, d_after, "expose", 0) == "Exposed a Flare. Frame A climbed.",
        "branch d exposed tier and frame")

    # --- describe branch e: plain move ---------------------------------------
    var same: Dictionary = make_state({0: 1}, {0: 1}, 0)
    expect(Events.describe(same, same, "move", 0) == "", "branch e plain move is empty")

    # --- purity ----------------------------------------------------------------
    var snapshot_before: Dictionary = best_before.duplicate(true)
    var snapshot_after: Dictionary = best_after.duplicate(true)
    Events.leader_line(best_before)
    Events.describe(best_before, best_after, "expose", 15)
    Events.top_tier(best_before)
    Events.exposed_cell(best_before, best_after)
    expect(best_before == snapshot_before, "inputs unchanged after pure calls (before)")
    expect(best_after == snapshot_after, "inputs unchanged after pure calls (after)")

    # --- seeded play: every line is calm and short -----------------------------
    var seeds_checked: int = 0
    for seed_value in range(1, 51):
        var state: Dictionary = Rules.new_game(seed_value)
        for _step in range(40):
            var next: Dictionary = {}
            var action: String = "move"
            var matches: Array = Rules.matches(state)
            if not matches.is_empty():
                next = Rules.expose(state, int(matches[0]))
                action = "expose"
            else:
                for direction in Rules.DIRECTIONS:
                    var trial: Dictionary = Rules.apply_move(state, direction)
                    if bool(trial["changed"]):
                        next = trial
                        break
            if next.is_empty() or not bool(next["changed"]):
                break
            var line: String = Events.describe(state, next, action, 16)
            expect(not line.contains("!"), "no exclamation in seed %d: %s" % [seed_value, line])
            expect(line.length() < 60, "line under 60 chars in seed %d: %s" % [seed_value, line])
            state = next
            seeds_checked += 1
            if bool(state["over"]):
                break
    expect(seeds_checked > 0, "seeded play produced actions")

    print("test_events: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
