extends SceneTree
## Dust & Gold progress: round trip, corrupt and wrong-typed files fall back to fresh().

const Rules = preload("res://scripts/dust_rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _write_raw(text: String) -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _snap(data: Dictionary) -> String:
    return JSON.stringify(data)


func _initialize() -> void:
    _cleanup()
    var defaults: Dictionary = Progress.fresh()
    expect(Rules.valid_board(defaults["board"]), "fresh progress holds a valid garden")
    expect(_snap(Progress.load_saved()) == _snap(defaults), "missing file loads fresh()")

    var data: Dictionary = Progress.fresh()
    var garden: Dictionary = Rules.place(data["board"], 0, Rules.REED)["state"]
    data["board"] = garden
    data["total_banked"] = 45
    data["sweeps"] = 2
    data["palette"] = 1
    expect(Progress.save(data), "progress saves")
    expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "temporary save file is renamed away")
    var loaded: Dictionary = Progress.load_saved()
    expect(int(loaded["total_banked"]) == 45 and int(loaded["sweeps"]) == 2, "totals round trip")
    expect(int(loaded["palette"]) == 1, "palette choice round trips")
    expect(_snap(loaded["board"]) == _snap(garden), "garden round trips exactly")

    _write_raw("{not json")
    expect(_snap(Progress.load_saved()) == _snap(defaults), "corrupt JSON falls back to fresh()")
    _write_raw("[1, 2, 3]")
    expect(_snap(Progress.load_saved()) == _snap(defaults), "a JSON array falls back to fresh()")

    var wrong: Dictionary = data.duplicate(true)
    wrong["total_banked"] = "lots"
    _write_raw(JSON.stringify(wrong))
    expect(_snap(Progress.load_saved()) == _snap(defaults), "string banked total falls back to fresh()")

    wrong = data.duplicate(true)
    wrong["total_banked"] = -5
    expect(_snap(Progress.validated(wrong)) == _snap(defaults), "negative banked total falls back")

    wrong = data.duplicate(true)
    wrong["palette"] = 9
    expect(_snap(Progress.validated(wrong)) == _snap(defaults), "palette out of range falls back")

    wrong = data.duplicate(true)
    wrong["palette"] = 1.5
    expect(_snap(Progress.validated(wrong)) == _snap(defaults), "fractional palette falls back")

    wrong = data.duplicate(true)
    wrong["version"] = 2
    expect(_snap(Progress.validated(wrong)) == _snap(defaults), "unknown version falls back")

    wrong = data.duplicate(true)
    wrong["board"] = {"seed": 1, "cells": "not a list", "turn": 0, "peak": 0, "sweeps": 0}
    expect(_snap(Progress.validated(wrong)) == _snap(defaults), "garden with wrong cell type falls back")

    wrong = data.duplicate(true)
    wrong["board"]["cells"][3] = {"kind": "stone", "age": 0, "dust": false}
    expect(_snap(Progress.validated(wrong)) == _snap(defaults), "garden with a string tile kind falls back")

    expect(_snap(Progress.validated("oops")) == _snap(defaults), "non-dictionary input falls back")

    var recorded: Dictionary = Progress.fresh()
    var next_board: Dictionary = Rules.new_board(9)
    Progress.record_sweep(recorded, 12, next_board)
    expect(int(recorded["total_banked"]) == 12 and int(recorded["sweeps"]) == 1, "a sweep adds its bank and count")
    expect(int(recorded["board"]["seed"]) == 9, "a sweep replaces the garden")
    Progress.record_sweep(recorded, -4, Rules.new_board(10))
    expect(int(recorded["total_banked"]) == 12 and int(recorded["sweeps"]) == 2, "a negative bank adds nothing")

    _cleanup()
    print("Dust & Gold progress: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
