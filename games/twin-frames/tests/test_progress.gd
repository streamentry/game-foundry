extends SceneTree
## Save/load round trip, atomic write, and rejection of tampered data.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func cleanup() -> void:
    for suffix in ["", ".tmp"]:
        var path: String = Progress.FILE_PATH + suffix
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_raw(text: String) -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _initialize() -> void:
    cleanup()
    var game: Dictionary = Rules.new_game(9)
    for d in ["left", "up", "right", "down", "left"]:
        game = Rules.apply_move(game, d)
    expect(Progress.save(120, true, game), "save succeeds")
    expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "atomic write leaves no temp file behind")
    var loaded: Dictionary = Progress.load_saved(1)
    expect(int(loaded["best"]) == 120, "best score survives a round trip")
    expect(bool(loaded["reduce_motion"]), "reduce-motion setting survives a round trip")
    expect(Rules.persistable(loaded["state"]) == Rules.persistable(game), "saved board, rng and move count restore exactly")
    expect((loaded["state"]["history"] as Array).is_empty(), "undo history is not restored from disk")
    expect(bool(loaded["state"]["over"]) == Rules.is_game_over(game), "game-over is recomputed on load")

    # A saved game that is already over still loads as a valid, over state.
    var over_game: Dictionary = Rules.new_game(3)
    var full_a: Array = []
    var full_b: Array = []
    for i in range(16):
        full_a.append(1 if i % 2 == 0 else 2)
        full_b.append(2 if i % 2 == 0 else 1)
    over_game["a"] = full_a
    over_game["b"] = full_b
    expect(Progress.save(5, false, over_game), "over state saves")
    expect(bool(Progress.load_saved(1)["state"]["over"]), "over state restores as over")

    # Tampered data: each case must fall back to a fresh game without crashing.
    var good: Dictionary = Progress.load_saved(1)
    var valid_raw: Dictionary = {"version": 1, "best": 50, "reduce_motion": false, "game": Rules.persistable(game)}
    var result: Dictionary = Progress.validated(valid_raw, 77)
    expect(int(result["best"]) == 50, "valid raw data keeps its best")

    var cases: Dictionary = {
        "tier 9": func(raw: Dictionary) -> void: raw["game"]["a"][0] = 9,
        "string cell": func(raw: Dictionary) -> void: raw["game"]["b"][2] = "x",
        "short board": func(raw: Dictionary) -> void: raw["game"]["a"] = [1, 2, 3],
        "zero rng": func(raw: Dictionary) -> void: raw["game"]["rng"] = 0,
        "negative score": func(raw: Dictionary) -> void: raw["game"]["score"] = -4,
        "fractional moves": func(raw: Dictionary) -> void: raw["game"]["moves"] = 2.5,
        "next_frame 2": func(raw: Dictionary) -> void: raw["game"]["next_frame"] = 2,
        "missing game": func(raw: Dictionary) -> void: raw.erase("game"),
    }
    for label in cases:
        var raw: Dictionary = valid_raw.duplicate(true)
        cases[label].call(raw)
        var out: Dictionary = Progress.validated(raw, 77)
        expect(Rules.persistable(out["state"]) == Rules.persistable(Rules.new_game(77)), "%s falls back to a fresh game" % label)
        expect(int(out["best"]) == 50, "%s keeps the valid best score" % label)

    var bad_version: Dictionary = valid_raw.duplicate(true)
    bad_version["version"] = 2
    var v_out: Dictionary = Progress.validated(bad_version, 77)
    expect(int(v_out["best"]) == 0, "unknown save version resets best and game")
    var bad_best: Dictionary = valid_raw.duplicate(true)
    bad_best["best"] = -10
    expect(int(Progress.validated(bad_best, 77)["best"]) == 0, "negative best is rejected")
    expect(int(Progress.validated([1, 2], 77)["best"]) == 0, "non-dictionary root is rejected")
    expect(not bool(Progress.validated({"version": 1, "reduce_motion": "yes"}, 77)["reduce_motion"]), "non-bool reduce_motion is ignored")

    # Corrupt file text never crashes and yields a fresh game.
    write_raw("{not json")
    var corrupt: Dictionary = Progress.load_saved(77)
    expect(int(corrupt["best"]) == 0 and (corrupt["state"]["history"] as Array).is_empty(), "corrupt JSON falls back to a fresh game")
    write_raw(JSON.stringify(valid_raw))
    expect(int(Progress.load_saved(77)["best"]) == 50, "a valid file written by hand loads")

    # Text size: the three offered sizes survive; old saves and odd values are 100%.
    var scaled: Dictionary = valid_raw.duplicate(true)
    scaled["text_scale"] = 1.5
    expect(is_equal_approx(float(Progress.validated(scaled, 77)["text_scale"]), 1.5), "a saved 150% text size loads")
    expect(is_equal_approx(float(Progress.validated(valid_raw, 77)["text_scale"]), 1.0), "a save without a text size defaults to 100%")
    scaled["text_scale"] = 3.0
    expect(is_equal_approx(float(Progress.validated(scaled, 77)["text_scale"]), 1.0), "an unsupported text size falls back to 100%")
    scaled["text_scale"] = "large"
    expect(is_equal_approx(float(Progress.validated(scaled, 77)["text_scale"]), 1.0), "a non-numeric text size falls back to 100%")
    expect(is_equal_approx(Progress.valid_scale(1.25), 1.25) and is_equal_approx(Progress.valid_scale(0.9), 1.0), "valid_scale keeps 125% and rejects 90%")
    expect(Progress.save(40, false, game, 1.25), "a save with a text size succeeds")
    expect(is_equal_approx(float(Progress.load_saved(77)["text_scale"]), 1.25), "a saved 125% text size comes back on load")

    cleanup()
    expect(good.has("state"), "load_saved always returns a state")
    print("Progress: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
