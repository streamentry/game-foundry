extends SceneTree
## Lifetime light log: validation, monotonic updates, once-per-board counting,
## summary text and atomic save/load.
const Records = preload("res://scripts/records.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func cleanup() -> void:
    for suffix in ["", ".tmp"]:
        var path: String = Records.FILE_PATH + suffix
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_raw(text: String) -> void:
    var file := FileAccess.open(Records.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


## Sixteen cells: the given tiers first, then empty.
func cells(values: Array) -> Array:
    var out: Array = []
    for i in range(16):
        out.append(values[i] if i < values.size() else 0)
    return out


func state_of(a: Array, b: Array, score: int, over: bool, moves: int = 3) -> Dictionary:
    return {"a": a, "b": b, "score": score, "moves": moves, "over": over}


func tier_flag(rec: Dictionary, tier: int) -> bool:
    return bool((rec["reached"] as Array)[tier])


func _initialize() -> void:
    cleanup()

    # empty()
    var blank: Dictionary = Records.empty()
    expect(int(blank["version"]) == 1, "empty has version 1")
    expect(int(blank["top_tier"]) == 0, "empty has top_tier 0")
    expect((blank["reached"] as Array).size() == 9, "empty reached has 9 entries")
    var any_true: bool = false
    for flag in blank["reached"]:
        any_true = any_true or bool(flag)
    expect(not any_true, "empty reached is all false")
    expect(int(blank["games_finished"]) == 0 and int(blank["best_score"]) == 0, "empty counters are zero")
    expect(String(blank["finished_seen"]) == "", "empty finished_seen is blank")

    # validated(): malformed roots and versions
    expect(Records.validated(null) == Records.empty(), "null falls back to empty")
    expect(Records.validated([1, 2]) == Records.empty(), "array root falls back to empty")
    expect(Records.validated({"best_score": 50}) == Records.empty(), "missing version falls back to empty")
    expect(Records.validated({"version": 2, "best_score": 50}) == Records.empty(), "wrong version falls back to empty")

    # validated(): wrong types, negatives, floats, huge numbers
    var base: Dictionary = {"version": 1, "top_tier": 3, "games_finished": 4, "best_score": 500, "finished_seen": "k"}
    var good: Dictionary = Records.validated(base)
    expect(int(good["top_tier"]) == 3 and int(good["games_finished"]) == 4, "valid fields are kept")
    expect(int(good["best_score"]) == 500 and String(good["finished_seen"]) == "k", "valid best and key are kept")

    var typed: Dictionary = base.duplicate(true)
    typed["top_tier"] = "3"
    typed["games_finished"] = true
    typed["best_score"] = "9"
    typed["finished_seen"] = 5
    var typed_out: Dictionary = Records.validated(typed)
    expect(int(typed_out["top_tier"]) == 0, "string top_tier falls back to 0")
    expect(int(typed_out["games_finished"]) == 0, "bool games_finished falls back to 0")
    expect(int(typed_out["best_score"]) == 0, "string best_score falls back to 0")
    expect(String(typed_out["finished_seen"]) == "", "non-string finished_seen falls back to blank")
    expect(int(typed_out["games_finished"]) == 0, "typed fields do not leak into other fields")

    var negative: Dictionary = base.duplicate(true)
    negative["best_score"] = -1
    negative["top_tier"] = -1
    negative["games_finished"] = -5
    var neg_out: Dictionary = Records.validated(negative)
    expect(int(neg_out["best_score"]) == 0, "negative best_score falls back to 0")
    expect(int(neg_out["top_tier"]) == 0, "negative top_tier falls back to 0")
    expect(int(neg_out["games_finished"]) == 0, "negative games_finished falls back to 0")

    var fractional: Dictionary = base.duplicate(true)
    fractional["best_score"] = 2.5
    fractional["top_tier"] = 2.5
    expect(int(Records.validated(fractional)["best_score"]) == 0, "fractional best_score falls back to 0")
    expect(int(Records.validated(fractional)["top_tier"]) == 0, "fractional top_tier falls back to 0")
    var whole_float: Dictionary = base.duplicate(true)
    whole_float["games_finished"] = 3.0
    expect(int(Records.validated(whole_float)["games_finished"]) == 3, "whole float 3.0 is accepted as 3")

    var over_tier: Dictionary = base.duplicate(true)
    over_tier["top_tier"] = 9
    expect(int(Records.validated(over_tier)["top_tier"]) == 0, "top_tier 9 is rejected")

    var huge: Dictionary = base.duplicate(true)
    huge["best_score"] = Records.MAX_COUNT + 1
    expect(int(Records.validated(huge)["best_score"]) == 0, "best_score above the cap is rejected")
    huge["best_score"] = Records.MAX_COUNT
    expect(int(Records.validated(huge)["best_score"]) == Records.MAX_COUNT, "best_score at the cap is kept")
    huge["games_finished"] = 1e300
    expect(int(Records.validated(huge)["games_finished"]) == 0, "absurdly large games_finished is rejected")

    var long_key: Dictionary = base.duplicate(true)
    long_key["finished_seen"] = "x".repeat(Records.MAX_KEY_LENGTH + 1)
    expect(String(Records.validated(long_key)["finished_seen"]) == "", "oversized finished_seen is dropped")

    # validated(): reached array problems
    var short_reached: Dictionary = base.duplicate(true)
    short_reached["reached"] = [false, true, true]
    expect(not tier_flag(Records.validated(short_reached), 1), "reached of the wrong length falls back to all false")
    var odd_flag: Dictionary = base.duplicate(true)
    odd_flag["reached"] = [false, "yes", false, false, false, false, false, false, false]
    expect(not tier_flag(Records.validated(odd_flag), 1), "non-bool reached entry falls back to all false")
    var index_zero: Dictionary = base.duplicate(true)
    index_zero["reached"] = [true, true, false, false, false, false, false, false, true]
    var zero_out: Dictionary = Records.validated(index_zero)
    expect(not tier_flag(zero_out, 0) and tier_flag(zero_out, 1) and tier_flag(zero_out, 8), "reached index 0 is unused and forced false")

    # note_state(): raises, never lowers
    var rec: Dictionary = Records.note_state(Records.empty(), state_of(cells([1, 2]), cells([8]), 40, false))
    expect(tier_flag(rec, 1) and tier_flag(rec, 2) and tier_flag(rec, 8), "note_state marks tiers from both frames")
    expect(not tier_flag(rec, 3), "note_state does not mark unseen tiers")
    expect(int(rec["top_tier"]) == 8, "note_state raises top_tier")
    expect(int(rec["best_score"]) == 40, "note_state raises best_score")
    var later: Dictionary = Records.note_state(rec, state_of(cells([3]), cells([]), 10, false))
    expect(int(later["top_tier"]) == 8, "a lower board never lowers top_tier")
    expect(int(later["best_score"]) == 40, "a lower score never lowers best_score")
    expect(tier_flag(later, 8) and tier_flag(later, 2), "old reached tiers stay reached")
    expect(tier_flag(later, 3), "new tiers are added")
    var higher: Dictionary = Records.note_state(later, state_of(cells([]), cells([]), 90, false))
    expect(int(higher["best_score"]) == 90, "a higher score raises best_score")

    # Inputs are never mutated.
    var rec_before: Dictionary = rec.duplicate(true)
    var over_state: Dictionary = state_of(cells([1, 2]), cells([3]), 12, true, 5)
    var state_before: Dictionary = over_state.duplicate(true)
    var after_state: Dictionary = Records.note_state(rec, over_state)
    var after_finished: Dictionary = Records.note_finished(rec, over_state)
    var fresh: Array = Records.newly_reached(rec, after_state)
    expect(rec == rec_before, "note_state and note_finished leave the record unmodified")
    expect(over_state == state_before, "update functions leave the state unmodified")
    expect(after_finished != rec, "note_finished returns a new dictionary")
    expect(fresh is Array, "newly_reached returns an array")

    # newly_reached()
    var before_none: Dictionary = Records.empty()
    var after_two_five: Dictionary = Records.note_state(before_none, state_of(cells([2, 5]), cells([]), 0, false))
    expect(Records.newly_reached(before_none, after_two_five) == [2, 5], "newly_reached lists new tiers ascending")
    var with_two: Dictionary = Records.note_state(before_none, state_of(cells([2]), cells([]), 0, false))
    var with_more: Dictionary = Records.note_state(with_two, state_of(cells([7, 5]), cells([]), 0, false))
    expect(Records.newly_reached(with_two, with_more) == [5, 7], "newly_reached skips tiers already reached")
    expect(Records.newly_reached(with_more, with_more) == [], "newly_reached is empty when nothing is new")

    # note_finished(): counts once per distinct finished board
    var finished_board: Dictionary = state_of(cells([1, 2]), cells([3]), 12, true, 5)
    var once: Dictionary = Records.note_finished(Records.empty(), finished_board)
    expect(int(once["games_finished"]) == 1, "first finished board counts once")
    var again: Dictionary = Records.note_finished(once, finished_board)
    expect(int(again["games_finished"]) == 1, "the same finished board is not counted twice")
    var other_board: Dictionary = state_of(cells([1, 2]), cells([3]), 12, true, 6)
    var two: Dictionary = Records.note_finished(again, other_board)
    expect(int(two["games_finished"]) == 2, "a different finished board counts again")
    var not_over: Dictionary = state_of(cells([1]), cells([]), 0, false)
    expect(int(Records.note_finished(Records.empty(), not_over)["games_finished"]) == 0, "a board that is not over counts nothing")
    expect(int(Records.note_finished(two, not_over)["games_finished"]) == 2, "an unfinished state leaves the count alone")

    # reached_count() and summary_line()
    expect(Records.reached_count(Records.empty()) == 0, "reached_count is 0 for an empty log")
    expect(Records.summary_line(Records.empty()) == "0 of 8 light tiers reached. Next: Pinhole.", "summary for an empty log names Pinhole")
    var partial: Dictionary = Records.note_state(Records.empty(), state_of(cells([1, 2, 3]), cells([]), 0, false))
    expect(Records.reached_count(partial) == 3, "reached_count counts tiers 1..8")
    expect(Records.summary_line(partial) == "3 of 8 light tiers reached. Next: Halo.", "summary names the lowest unreached tier")
    var skipped: Dictionary = Records.note_state(Records.empty(), state_of(cells([1, 3, 8]), cells([]), 0, false))
    expect(Records.summary_line(skipped) == "3 of 8 light tiers reached. Next: Glint.", "summary skips to the lowest gap")
    var full: Dictionary = Records.note_state(Records.empty(), state_of(cells([1, 2, 3, 4, 5, 6, 7, 8]), cells([]), 0, false))
    expect(Records.reached_count(full) == 8, "all eight tiers count as eight")
    expect(Records.summary_line(full) == "All 8 light tiers reached.", "summary for a complete log")

    # counts_line()
    var counted: Dictionary = Records.note_state(once, state_of(cells([]), cells([]), 40, false))
    counted = Records.note_finished(counted, other_board)
    expect(Records.counts_line(counted) == "Games finished 2    Best score 40", "counts_line shows finished games and best score")
    expect(Records.counts_line(Records.empty()) == "Games finished 0    Best score 0", "counts_line for an empty log")

    # save / load round trip with atomic write
    cleanup()
    var saved: Dictionary = Records.note_finished(Records.note_state(Records.empty(), state_of(cells([1, 4, 8]), cells([2]), 77, false)), finished_board)
    expect(Records.save_records(saved), "save_records succeeds")
    expect(FileAccess.file_exists(Records.FILE_PATH), "save_records writes the file")
    expect(not FileAccess.file_exists(Records.FILE_PATH + ".tmp"), "atomic save leaves no temp file behind")
    var loaded: Dictionary = Records.load_records()
    expect(loaded == Records.validated(saved), "round trip restores the validated record")
    expect(int(loaded["best_score"]) == 77 and int(loaded["games_finished"]) == 1, "round trip keeps counters")
    expect(tier_flag(loaded, 4) and tier_flag(loaded, 8) and not tier_flag(loaded, 5), "round trip keeps reached tiers exactly")

    # corrupt and tampered files
    write_raw("{not json")
    expect(Records.load_records() == Records.empty(), "corrupt JSON loads as empty")
    write_raw("{\"version\":1,\"best_score\":\"x\",\"games_finished\":-3}")
    var tampered: Dictionary = Records.load_records()
    expect(int(tampered["best_score"]) == 0 and int(tampered["games_finished"]) == 0, "tampered fields load as zero")

    cleanup()
    expect(not FileAccess.file_exists(Records.FILE_PATH), "test leaves no records file behind")
    print("Records: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
