extends SceneTree
## Dust & Gold pure rules: letting go beats clinging, determinism, edge cases, no mutation.

const Rules = preload("res://scripts/dust_rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _snap(state: Dictionary) -> String:
    return JSON.stringify(state)


func _blank() -> Dictionary:
    var cells: Array = []
    for _index in range(Rules.CELL_COUNT):
        cells.append({"kind": Rules.EMPTY, "age": 0, "dust": false})
    return {"seed": 0, "cells": cells, "turn": 0, "peak": 0, "sweeps": 0}


func _set_cell(state: Dictionary, index: int, kind: int, age: int) -> void:
    state["cells"][index] = {"kind": kind, "age": age, "dust": age >= Rules.DUST_AGE}


func _first_open(state: Dictionary) -> int:
    for index in range(Rules.CELL_COUNT):
        var cell: Dictionary = state["cells"][index]
        if int(cell["kind"]) == Rules.EMPTY and not bool(cell["dust"]):
            return index
    return -1


func _kind_for(turn: int) -> int:
    return Rules.STONE + (turn % 3)


## Plays a fixed number of placements. Letting go sweeps as soon as beauty dips
## below the peak; clinging only sweeps when forced by a locked garden.
func _run(seed_value: int, placements: int, letting_go: bool) -> int:
    var state: Dictionary = Rules.new_board(seed_value)
    var total: int = 0
    var placed: int = 0
    var guard: int = 0
    while placed < placements and guard < 2000:
        guard += 1
        var cell: int = _first_open(state)
        if cell < 0 or Rules.is_locked(state):
            var forced: Dictionary = Rules.sweep(state)
            total += int(forced["banked"])
            state = forced["state"]
            continue
        var result: Dictionary = Rules.place(state, cell, _kind_for(placed))
        state = result["state"]
        placed += 1
        if letting_go and Rules.beauty(state) < int(state["peak"]):
            var swept: Dictionary = Rules.sweep(state)
            total += int(swept["banked"])
            state = swept["state"]
    return total


func _tiles_board(age: int) -> Dictionary:
    var state: Dictionary = _blank()
    _set_cell(state, 0, Rules.STONE, age)
    _set_cell(state, 1, Rules.REED, age)
    _set_cell(state, 2, Rules.POOL, age)
    state["turn"] = 4
    return state


func _initialize() -> void:
    # Board construction and determinism
    var board: Dictionary = Rules.new_board(7)
    expect(Rules.valid_board(board), "new board is valid")
    expect(board["cells"].size() == Rules.CELL_COUNT, "board has 36 squares")
    expect(Rules.tile_count(board) == 2, "a new garden starts with exactly two tiles")
    expect(Rules.dust_count(board) == 0 and not Rules.is_locked(board), "a new garden is clear and unlocked")
    expect(_snap(Rules.new_board(7)) == _snap(board), "same seed gives the same board")
    expect(_snap(Rules.new_board(8)) != _snap(board), "different seed gives a different board")
    expect(_snap(_run_pair(3)) == _snap(_run_pair(3)), "identical placements give identical gardens")

    # Placement: valid, pure and aging
    var open: int = _first_open(board)
    var before: String = _snap(board)
    var placed: Dictionary = Rules.place(board, open, Rules.REED)
    expect(bool(placed["ok"]), "placing on an open square succeeds")
    expect(_snap(board) == before, "a successful place leaves the input untouched")
    var after: Dictionary = placed["state"]
    var cell: Dictionary = after["cells"][open]
    expect(int(cell["kind"]) == Rules.REED and int(cell["age"]) == 1, "placed tile is one turn old")
    expect(int(after["turn"]) == int(board["turn"]) + 1, "a placement advances one turn")

    var occupied: Dictionary = Rules.place(after, open, Rules.POOL)
    expect(not bool(occupied["ok"]), "occupied square refused")
    expect(_snap(occupied["state"]) == _snap(after), "refused place returns the unchanged state")
    expect(not bool(Rules.place(after, -1, Rules.STONE)["ok"]), "negative square refused")
    expect(not bool(Rules.place(after, Rules.CELL_COUNT, Rules.STONE)["ok"]), "square past the end refused")
    expect(not bool(Rules.place(after, _first_open(after), 0)["ok"]), "empty kind refused")
    expect(not bool(Rules.place(after, _first_open(after), 4)["ok"]), "unknown kind refused")

    # Tile ageing: fading at age 4, dust at age 6, dust never ages further
    var single: Dictionary = _blank()
    var fresh_beauty: int = Rules.beauty(_tiles_board(1))
    expect(fresh_beauty == 2 + 3 + 4 + 2 + 3, "fresh stone, reed and pool with two bonuses score 14")
    expect(Rules.beauty(_tiles_board(4)) < fresh_beauty, "fading tiles score less than fresh tiles")
    var aged: Dictionary = Rules.age_step(_set_one(single), 5)
    var aged_cell: Dictionary = aged["state"]["cells"][0]
    expect(bool(aged_cell["dust"]) and int(aged_cell["age"]) == Rules.DUST_AGE, "a tile turns to dust at age six")
    var again: Dictionary = Rules.age_step(aged["state"], 3)
    expect(int(again["state"]["cells"][0]["age"]) == Rules.DUST_AGE, "dust does not age further")
    expect(Rules.age_step(single, 0)["ok"] and _snap(Rules.age_step(single, 0)["state"]) == _snap(single), "zero ageing steps change nothing")
    expect(not bool(Rules.age_step(single, -1)["ok"]), "negative ageing refused")
    expect(not bool(Rules.age_step(single, Rules.MAX_AGE_STEPS + 1)["ok"]), "oversized ageing refused")

    # Beauty: adjacency, symmetry and dust penalty
    var pair: Dictionary = _blank()
    _set_cell(pair, 0, Rules.REED, 1)
    _set_cell(pair, 1, Rules.POOL, 1)
    expect(Rules.beauty(pair) == 3 + 4 + 3, "reed beside pool scores points and a complementary bonus")
    var same: Dictionary = _blank()
    _set_cell(same, 0, Rules.STONE, 1)
    _set_cell(same, 1, Rules.STONE, 1)
    expect(Rules.beauty(same) == 2 + 2 + 1, "two stones earn a small matching bonus")
    var apart: Dictionary = _blank()
    _set_cell(apart, 0, Rules.REED, 1)
    _set_cell(apart, 5, Rules.POOL, 1)
    expect(Rules.beauty(apart) == 3 + 4, "unconnected tiles earn no bonus")
    var dusty: Dictionary = _blank()
    _set_cell(dusty, 0, Rules.STONE, Rules.DUST_AGE)
    expect(Rules.beauty(dusty) == 0, "beauty never drops below zero")
    _set_cell(dusty, 1, Rules.POOL, 1)
    expect(Rules.beauty(dusty) == 4 - Rules.DUST_PENALTY, "dust subtracts from beauty")
    var ordering: bool = true
    for left in Rules.POOL + 1:
        for right in Rules.POOL + 1:
            if Rules.pair_bonus(left, right) != Rules.pair_bonus(right, left):
                ordering = false
    expect(ordering, "pair bonus is symmetric for all kinds")

    # Lock and blocked squares
    expect(not Rules.is_locked(_with_dust(17)), "seventeen dust squares do not lock")
    expect(Rules.is_locked(_with_dust(Rules.LOCK_DUST)), "eighteen dust squares lock the garden")
    var locked: Dictionary = _with_dust(Rules.LOCK_DUST)
    expect(not bool(Rules.place(locked, _first_open(locked), Rules.STONE)["ok"]), "locked garden refuses placement")
    var dust_square: Dictionary = _with_dust(1)
    expect(not bool(Rules.place(dust_square, 0, Rules.STONE)["ok"]), "dust square refuses placement")

    # Sweep and banking
    expect(not bool(Rules.sweep(_blank())["ok"]), "an empty garden cannot be swept")
    var young: Dictionary = _tiles_board(1)
    young["turn"] = 2
    young["peak"] = Rules.beauty(young)
    expect(Rules.banked_value(young) == 0, "a garden younger than the minimum banks nothing")
    var at_peak: Dictionary = _tiles_board(1)
    at_peak["peak"] = Rules.beauty(at_peak)
    expect(Rules.banked_value(at_peak) == 14, "sweeping at the peak banks full beauty")
    var decayed: Dictionary = _tiles_board(4)
    decayed["peak"] = 14
    expect(Rules.banked_value(decayed) == 5, "sweeping after decay banks beauty squared over peak")
    expect(Rules.banked_value(decayed) < Rules.banked_value(at_peak), "waiting past the peak banks less")
    var locked_board: Dictionary = _locked_pools()
    var unlocked_value: int = int(floor(float(Rules.beauty(locked_board) * Rules.beauty(locked_board)) / float(Rules.beauty(locked_board))))
    expect(Rules.banked_value(locked_board) == int(floor(float(unlocked_value) / float(Rules.LOCKED_SWEEP_DIVISOR))), "a locked garden banks a tenth")
    var before_sweep: String = _snap(at_peak)
    var swept: Dictionary = Rules.sweep(at_peak)
    expect(bool(swept["ok"]) and int(swept["banked"]) == 14, "sweep reports the banked value")
    expect(_snap(at_peak) == before_sweep, "sweep leaves the input untouched")
    expect(int(swept["state"]["sweeps"]) == 1 and Rules.tile_count(swept["state"]) == 2, "sweep gives a fresh garden with its starter tiles")

    # Counter-intuitive rule: letting go beats clinging over the same placements
    var letting_total: int = 0
    var clinging_total: int = 0
    for seed_value in [1, 7, 42]:
        var letting: int = _run(seed_value, 60, true)
        var clinging: int = _run(seed_value, 60, false)
        letting_total += letting
        clinging_total += clinging
        expect(letting > clinging, "seed %d: sweeping near the peak banks more than clinging" % seed_value)
        expect(letting == _run(seed_value, 60, true), "seed %d: the same strategy replays identically" % seed_value)
    expect(letting_total > 10 * clinging_total + 1, "letting go banks many times what clinging banks")

    # Palettes
    expect(Rules.unlocked_palettes(0) == ["Sand"], "a new player has only the first palette")
    expect(Rules.unlocked_palettes(40).has("Moss"), "forty banked unlocks Moss")
    expect(Rules.unlocked_palettes(260).size() == Rules.PALETTE_UNLOCKS.size(), "enough banking unlocks every palette")
    expect(Rules.unlocked_palettes(-1).is_empty(), "negative banking unlocks nothing")

    # Visual helpers
    expect(Rules.fade_towards(0.2, 0.8, 0.0, 2.0) == 0.2, "no time passed means no fade change")
    var step: float = Rules.fade_towards(0.0, 1.0, 0.1, 2.0)
    expect(step > 0.0 and step < 1.0, "fade moves toward target")
    expect(Rules.fade_towards(0.0, 1.0, 10.0, 2.0) == 1.0, "fade never overshoots")
    expect(Rules.fade_target(_cell(Rules.STONE, Rules.DUST_AGE)) == 1.0, "dust fades fully")
    expect(Rules.fade_target(_cell(Rules.STONE, 4)) == 0.35, "fading tiles show a partial fade")

    # Validation and canonical form
    expect(not Rules.valid_board("nope"), "a string is not a board")
    var short: Dictionary = Rules.new_board(3)
    short["cells"].pop_back()
    expect(not Rules.valid_board(short), "a board with missing squares is rejected")
    var bad_kind: Dictionary = Rules.new_board(3)
    bad_kind["cells"][0] = {"kind": 9, "age": 0, "dust": false}
    expect(not Rules.valid_board(bad_kind), "an unknown tile kind is rejected")
    var bad_dust: Dictionary = Rules.new_board(3)
    bad_dust["cells"][0] = {"kind": Rules.STONE, "age": 2, "dust": true}
    expect(not Rules.valid_board(bad_dust), "dust on a young tile is rejected")
    var floats: Dictionary = Rules.new_board(3)
    floats["turn"] = 2.0
    expect(Rules.valid_board(floats) and typeof(Rules.canonical(floats)["turn"]) == TYPE_INT, "whole floats are accepted and made into ints")
    var fractional: Dictionary = Rules.new_board(3)
    fractional["turn"] = 2.5
    expect(not Rules.valid_board(fractional), "fractional turn is rejected")

    print("Dust & Gold rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _run_pair(seed_value: int) -> Dictionary:
    var state: Dictionary = Rules.new_board(seed_value)
    for turn in range(6):
        var result: Dictionary = Rules.place(state, _first_open(state), _kind_for(turn))
        state = result["state"]
    return state


func _set_one(state: Dictionary) -> Dictionary:
    _set_cell(state, 0, Rules.STONE, 1)
    return state


func _cell(kind: int, age: int) -> Dictionary:
    return {"kind": kind, "age": age, "dust": age >= Rules.DUST_AGE}


func _with_dust(count: int) -> Dictionary:
    var state: Dictionary = _blank()
    for index in range(count):
        _set_cell(state, index, Rules.STONE, Rules.DUST_AGE)
    state["turn"] = 10
    return state


func _locked_pools() -> Dictionary:
    var state: Dictionary = _with_dust(Rules.LOCK_DUST)
    for index in range(Rules.LOCK_DUST, Rules.CELL_COUNT):
        _set_cell(state, index, Rules.POOL, 1)
    state["peak"] = Rules.beauty(state)
    return state
