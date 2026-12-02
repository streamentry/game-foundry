extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
    if not ok:
        failures += 1
        push_error(what)


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    # CI isolates XDG_DATA_HOME. This test writes a local playtest save, so it
    # snapshots the save first and restores it afterwards; later tests see the same state.
    const SAVE := "user://playtest_v1.json"
    var had_save := FileAccess.file_exists(SAVE)
    var before := FileAccess.get_file_as_string(SAVE) if had_save else ""
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    # Coach is already done so hint presses are not consumed by the coach card.
    scene.coach_step = scene.COACH.size()
    test_hint_ladder(scene)
    test_archive_marks(scene)
    await test_milestones(scene)
    test_today_offer(scene)
    test_undo_stress(scene)
    scene.queue_free()
    await process_frame
    await test_old_save_reload()
    if had_save:
        var f := FileAccess.open(SAVE, FileAccess.WRITE)
        if f != null:
            f.store_string(before)
            f.close()
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    print("JOURNEY_FAILURES: ", failures)
    quit(0 if failures == 0 else 1)


func test_hint_ladder(scene) -> void:
    scene.level(0)
    scene.restart_puzzle()
    scene.assisted.erase(0)
    var p: Dictionary = scene.puzzle()
    var words: Array = R.LEVELS[0]["words"]
    var first: Dictionary = R.hint(p, scene.placed)
    check(first["kind"] == "forced" or first["kind"] == "inspect", "level 0 blank board gives a slot hint")

    # Step 1: point at the slot, do not list the words.
    scene.hint()
    var note: String = scene.note
    check(note.contains("Start with"), "step 1 says Start with")
    for w in words:
        check(not note.contains(w), "step 1 does not reveal word %s" % w)
    check(scene.selected == first["slot"], "step 1 selects the hinted slot")
    check(scene.hint_stage == 1, "step 1 arms the ladder")
    check(0 in scene.assisted, "step 1 counts as assisted")

    # Step 2: list the words that still fit.
    scene.hint()
    note = scene.note
    check(not note.contains("Start with"), "step 2 leaves step 1 wording")
    if first["kind"] == "inspect":
        var any_word := false
        for w in words:
            if note.contains(w):
                any_word = true
        check(any_word, "step 2 lists at least one fitting word")
    else:
        check(note.contains("Look at"), "step 2 forced copy")
    check(scene.hint_stage == 0, "step 2 resets the ladder")
    check(0 in scene.assisted, "step 2 keeps assisted")

    # A correct word placed on the board resets the ladder back to step 1.
    var slot: int = scene.selected
    scene.select_slot(slot)
    scene.put(p["words"].find(p["answer"][slot]))
    scene.hint()
    check(scene.note.contains("Start with"), "after a placed word the hint starts again at step 1")
    check(scene.hint_stage == 1, "after a placed word the ladder is armed again")


func test_archive_marks(scene) -> void:
    # Puzzle 1 filed, puzzle 2 with one word placed, puzzle 10 untouched.
    if not 0 in scene.solved:
        scene.solved.append(0)
    scene.boards.erase("9")
    scene.level(1)
    scene.select_slot(0)
    var p: Dictionary = scene.puzzle()
    scene.put(p["words"].find(p["answer"][0]))
    scene.level(2)
    scene._open_archive()

    var tiles := {}
    for b in scene.sheet_layer.find_children("*", "Button", true, false):
        tiles[b.accessibility_name] = b
    var filed_tile = tiles.get("Puzzle 1, filed")
    var progress_tile = tiles.get("Puzzle 2, in progress")
    var blank_tile = tiles.get("Puzzle 10")
    check(filed_tile != null, "puzzle 1 tile is named filed")
    check(filed_tile != null and filed_tile.get_node_or_null("FiledMark") != null, "filed tile has a FiledMark")
    check(filed_tile != null and filed_tile.get_node_or_null("ProgressMark") == null, "filed tile has no ProgressMark")
    check(progress_tile != null, "puzzle 2 tile is named in progress")
    check(progress_tile != null and progress_tile.get_node_or_null("ProgressMark") != null, "in-progress tile has a ProgressMark")
    check(progress_tile != null and progress_tile.get_node_or_null("FiledMark") == null, "in-progress tile has no FiledMark")
    check(blank_tile != null and blank_tile.get_node_or_null("FiledMark") == null, "untouched tile has no FiledMark")
    check(blank_tile != null and blank_tile.get_node_or_null("ProgressMark") == null, "untouched tile has no ProgressMark")

    var has_count := false
    for l in scene.sheet_layer.find_children("*", "Label", true, false):
        if l.text.contains("of 24 filed"):
            has_count = true
    check(has_count, "archive section header shows a filed count out of 24")

    check(scene.in_progress(1), "puzzle 2 with a placed word counts as in progress")
    check(not scene.in_progress(9), "untouched puzzle 10 is not in progress")
    scene._close_sheets()


func test_milestones(scene) -> void:
    # The FILED sheet defers focus to its primary button; let that run before the sheet closes.
    for n in [0, 1, 9, 11, 24, 26]:
        check(scene.milestone_text(n) == "", "no milestone line for %d" % n)
    check(scene.milestone_text(10).contains("10th"), "milestone 10 reads 10th")
    check(scene.milestone_text(25).contains("25th"), "milestone 25 reads 25th")
    check(scene.milestone_text(100).contains("100th"), "milestone 100 reads 100th")
    var ordinals := {1: "1st", 2: "2nd", 3: "3rd", 11: "11th", 12: "12th", 13: "13th", 21: "21st", 22: "22nd", 101: "101st", 111: "111th"}
    for n in ordinals:
        check(scene.ordinal(n) == ordinals[n], "ordinal %d is %s" % [n, ordinals[n]])

    # Solve level 3 as the tenth filed puzzle; the sheet adds the milestone line once.
    var ids: Array = []
    for k in range(10, 19):
        ids.append(k)
    scene.solved = ids
    scene.assisted.clear()
    scene.level(3)
    scene.restart_puzzle()
    var p: Dictionary = scene.puzzle()
    for k in scene.placed.size():
        scene.select_slot(k)
        scene.put(p["words"].find(p["answer"][k]))
    check(R.complete(p, scene.placed), "level 3 solved in the milestone test")
    check(scene.solved.size() == 10, "tenth puzzle is filed")
    scene._show_filed()
    await process_frame
    var line = scene.sheet_layer.find_child("MilestoneLine", true, false)
    check(line != null, "first filing shows MilestoneLine")
    check(line != null and line.text.contains("10th"), "MilestoneLine names the 10th puzzle")
    scene._close_sheets()

    # Reopening the already-filed puzzle must not repeat the milestone.
    scene.level(3)
    scene._show_filed()
    await process_frame
    check(scene.sheet_layer.find_child("MilestoneLine", true, false) == null, "reopened filed puzzle shows no MilestoneLine")
    scene._close_sheets()
    await process_frame


func test_today_offer(scene) -> void:
    var today: int = scene.today_index()
    while today in scene.solved:
        scene.solved.erase(today)
    scene.coach_step = scene.COACH.size()

    # Launch offer: a back issue, coach done, today's paper unsolved.
    scene.level(0)
    check(scene.should_offer_today(), "offer shows on a back issue once the coach is done")
    scene.today_offer = scene.should_offer_today()
    scene.render()
    check(scene.coach_ok.visible, "offer shows the tip button")
    check(scene.coach_ok.text == "Open it", "offer button reads Open it")
    check(scene.coach_label.text.contains("Today's paper is in"), "offer copy names today's paper")

    # Open it: go to today's paper and clear the offer.
    scene._tip_button()
    check(scene.index == today, "Open it opens today's paper")
    check(scene.today_offer == false, "Open it clears the offer")
    check(scene.should_offer_today() == false, "no offer once on today's paper")

    # Placing a word is a real move and clears the offer.
    scene.level(0)
    scene.restart_puzzle()
    scene.today_offer = true
    scene.render()
    var p: Dictionary = scene.puzzle()
    scene.select_slot(0)
    scene.put(p["words"].find(p["answer"][0]))
    check(scene.today_offer == false, "placing a word clears the offer")
    check(scene.coach_ok.visible == false, "tip button hides after a placed word")

    # Today's paper already filed: no offer.
    scene.level(0)
    scene.solved.append(today)
    check(scene.should_offer_today() == false, "no offer when today's paper is solved")
    while today in scene.solved:
        scene.solved.erase(today)

    # Still coaching: no offer, and the button reads Got it.
    scene.coach_step = 0
    check(scene.should_offer_today() == false, "no offer while coaching")
    scene.render()
    check(scene.coach_ok.text == "Got it", "coaching button reads Got it")
    scene.coach_step = scene.COACH.size()
    scene.today_offer = false
    scene.render()


# G4: seeded random put/erase/undo/restart sequences must match a reference stack.
func test_undo_stress(scene) -> void:
    var rng := RandomNumberGenerator.new()
    for lv in [0, 5, 24, 40]:
        rng.seed = 1000 + lv
        scene.level(lv)
        scene.restart_puzzle()
        var ref: Array = scene.undo_stack.duplicate()
        ref.append(scene.placed.duplicate())
        var first: Array = ref[0].duplicate()
        var n_words: int = scene.puzzle()["words"].size()
        for step in 400:
            var before: Array = scene.placed.duplicate()
            var roll := rng.randi_range(0, 9)
            if roll <= 4:
                scene.select_slot(rng.randi_range(0, scene.placed.size() - 1))
                scene.put(rng.randi_range(0, n_words - 1))
                if scene.placed != before:
                    ref.append(scene.placed.duplicate())
            elif roll <= 6:
                scene.select_slot(rng.randi_range(0, scene.placed.size() - 1))
                scene.erase()
                if scene.placed != before:
                    ref.append(scene.placed.duplicate())
            elif roll <= 8:
                var had_undo: bool = not scene.undo_stack.is_empty()
                scene.undo()
                if had_undo:
                    ref.pop_back()
            else:
                scene.restart_puzzle()
                ref.append(scene.placed.duplicate())
            check(scene.placed == ref[ref.size() - 1], "undo stress level %d step %d matches reference" % [lv, step])
            check(scene.undo_stack.size() == ref.size() - 1, "undo stack depth level %d step %d" % [lv, step])
            check(not R.board(scene.puzzle(), scene.placed).is_empty(), "board stays legal level %d step %d" % [lv, step])
            if failures > 20:
                return
        while not scene.undo_stack.is_empty():
            scene.undo()
        check(scene.placed == first, "undo all the way back to the first page level %d" % lv)


# P1: a version-1 save written before this change (JSON numbers become floats,
# no new keys) reloads as the same unfinished board and is not marked filed.
func test_old_save_reload() -> void:
    var old := {"version": 1, "state": {"level": 3, "placed": [-1, 0, -1, -1],
        "boards": {"3": [-1, 0, -1, -1]}, "solved": [], "assisted": [], "fit_only": false,
        "coach": 3, "reduced_motion": false}}
    var p: Dictionary = R.LEVELS[3]
    # Make the saved board legal: put the answer word of slot 1 there.
    var w: int = p["words"].find(p["answer"][1])
    old["state"]["placed"] = [-1, w, -1, -1]
    old["state"]["boards"]["3"] = [-1, w, -1, -1]
    var f := FileAccess.open("user://playtest_v1.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(old))
    f.close()
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    check(scene.index == 3, "old save reopens its puzzle")
    check(scene.placed == [-1, w, -1, -1], "old save restores the board")
    for x in scene.placed:
        check(x is int, "board cells load as ints")
    check(not R.complete(p, scene.placed), "a half-filled board does not read as complete")
    scene.persist()
    check(not 3 in scene.solved, "a reloaded half-filled board is not filed")
    var chip_used: bool = w in scene.placed
    check(chip_used, "the placed word is recognised as used after reload")
    scene.queue_free()
    await process_frame
