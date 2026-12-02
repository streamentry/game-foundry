extends SceneTree
const R = preload("res://scripts/rules.gd")
const Advice = preload("res://scripts/advice.gd")
const SAVE_PATH := "user://playtest_v1.json"
var failures := 0


func check(ok: bool, what: String) -> void:
    if not ok:
        failures += 1
        push_error(what)


func _initialize() -> void:
    call_deferred("run")


func clear_save() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func write_save(state: Dictionary) -> void:
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    f.store_string(JSON.stringify({"version": 1, "state": state}))
    f.close()


func new_scene():
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    return scene


func snapshot_of(s) -> Dictionary:
    return {
        "hands": s.hands.duplicate(true), "kept": s.kept.duplicate(true), "crib": s.crib.duplicate(true),
        "starter": s.starter, "stock": s.stock.duplicate(true), "seq": s.seq.duplicate(true),
        "total": s.total, "turn": s.turn, "last": s.last, "scores": s.scores.duplicate(true),
        "phase": s.phase, "dealer": s.dealer,
    }


func scenario_old_save() -> void:
    clear_save()
    write_save({"scores": [40, 35], "dealer": 1, "coach": 3, "best_hand": 12})
    var scene = new_scene()
    await process_frame
    check(scene.scores == [40, 35], "old save: scores load")
    check(scene.best_hand == 12, "old save: best_hand loads")
    check(scene.phase == "discard", "old save: starts in discard")
    check(scene.hands[0].size() == 6, "old save: six cards dealt")
    check(scene.matches_played == 0, "old save: no record yet")
    scene.queue_free()
    await process_frame


func scenario_resume_peg() -> void:
    clear_save()
    var scene = new_scene()
    await process_frame
    scene.qa_reset(7)
    scene.coach_step = 3
    scene.pick(scene.hands[0][0])
    scene.pick(scene.hands[0][1])
    scene.discard()
    if scene.turn == 0 and scene.phase == "peg":
        var legal: Array = R.legal(scene.hands[0], scene.total)
        if not legal.is_empty():
            scene.human_play(legal[0])
    check(scene.phase == "peg", "resume peg: reached pegging before save")
    scene.persist()
    var before := snapshot_of(scene)
    scene.queue_free()
    await process_frame
    var again = new_scene()
    await process_frame
    var after := snapshot_of(again)
    for k in before.keys():
        check(after[k] == before[k], "resume peg: %s differs before=%s after=%s" % [k, str(before[k]), str(after[k])])
    again.queue_free()
    await process_frame


func scenario_resume_discard() -> void:
    clear_save()
    var scene = new_scene()
    await process_frame
    scene.qa_reset(5)
    scene.persist()
    var hand0: Array = scene.hands[0].duplicate()
    var hand1: Array = scene.hands[1].duplicate()
    scene.queue_free()
    await process_frame
    var again = new_scene()
    await process_frame
    check(again.phase == "discard", "resume discard: still discarding")
    check(again.hands[0] == hand0, "resume discard: human hand identical")
    check(again.hands[1] == hand1, "resume discard: computer hand identical")
    again.queue_free()
    await process_frame


func scenario_corrupt_round() -> void:
    clear_save()
    var stock: Array = []
    for i in range(11, 51):
        stock.append(i)
    write_save({"scores": [0, 0], "dealer": 0, "coach": 3, "round": {
        "phase": "discard", "dealer": 0, "hands": [[0, 1, 2, 3, 4, 4], [5, 6, 7, 8, 9, 10]],
        "kept": [[], []], "crib": [], "starter": -1, "stock": stock, "seq": [], "total": 0,
        "turn": 1, "last": -1, "passed": [false, false]}})
    var scene = new_scene()
    await process_frame
    check(scene.phase == "discard", "corrupt round: falls back to discard")
    check(scene.hands[0].size() == 6 and scene.hands[1].size() == 6, "corrupt round: six cards each")
    var seen := {}
    for c in scene.hands[0] + scene.hands[1] + scene.stock:
        seen[c] = true
    check(seen.size() == 52, "corrupt round: fresh deal holds all 52 distinct cards")
    scene.queue_free()
    await process_frame


func scenario_record_once() -> void:
    clear_save()
    var scene = new_scene()
    await process_frame
    scene.qa_reset(21)
    scene.scores = [119, 50]
    var rounds := 0
    while scene.phase != "finished" and rounds < 10:
        rounds += 1
        if scene.phase == "discard" and scene.hands[0].size() >= 2:
            scene.pick(scene.hands[0][0])
            scene.pick(scene.hands[0][1])
            scene.discard()
        if scene.phase == "peg":
            for _step in range(16):
                if scene.phase != "peg":
                    break
                var legal: Array = R.legal(scene.hands[0], scene.total) if scene.turn == 0 else []
                if legal.is_empty():
                    break
                scene.human_play(legal[0])
        if scene.phase == "counted":
            for _k in 60:
                if scene.phase != "counted" or scene.count_index >= scene.count_steps.size():
                    break
                scene._reveal_next()
            if scene.phase == "counted":
                scene.deal()
    check(scene.phase == "finished", "record: match finished within 10 rounds")
    scene.persist()
    scene.render()
    scene.sheets.show_win()
    await process_frame
    scene.persist()
    scene.render()
    scene.sheets.show_win()
    scene._record_match()
    await create_timer(0.9).timeout
    check(scene.matches_played == 1, "record: one finished match counted once")
    check(scene.record_line() != "", "record: menu line appears")
    scene.queue_free()
    await process_frame
    var again = new_scene()
    await process_frame
    check(again.matches_played == 1, "record: count survives reload")
    again.queue_free()
    await process_frame


func scenario_qa_win_not_recorded() -> void:
    clear_save()
    var scene = new_scene()
    await process_frame
    scene.qa_mode("win")
    check(scene.matches_played == 0, "qa win: does not write a record")
    scene.queue_free()
    await process_frame


func scenario_practice_hint() -> void:
    clear_save()
    var scene = new_scene()
    await process_frame
    var found := false
    for seed_value in [7, 11, 3, 5, 21]:
        scene.qa_reset(seed_value)
        scene.teach = true
        scene.pick(scene.hands[0][0])
        scene.pick(scene.hands[0][1])
        scene.discard()
        if scene.phase == "peg" and scene.turn == 0:
            found = true
            var hint: String = scene.peg_hint()
            check(hint.begins_with(" Practice: "), "practice hint: starts with Practice, got '%s'" % hint)
            var advice: Dictionary = Advice.peg_advice(scene.hands[0], scene.seq, scene.total)
            check(advice["card"] in R.legal(scene.hands[0], scene.total), "practice hint: advised card is legal")
            check(scene.narr.text.ends_with(hint), "practice hint: shown in narration while pegging")
            scene.teach = false
            check(scene.peg_hint() == "", "practice hint: empty when switch is off")
            break
    check(found, "practice hint: reached a pegging turn for the player")
    scene.queue_free()
    await process_frame


func scenario_best_hand() -> void:
    for prior in [12, 29]:
        clear_save()
        var scene = new_scene()
        await process_frame
        scene.qa_reset(3)
        scene.phase = "peg"
        scene.hands = [[], []]
        scene.kept = [[4, 17, 30, 49], [0, 1, 2, 5]]
        scene.crib = [6, 7, 8, 9]
        scene.starter = 43
        scene.best_hand = prior
        scene.reduced_motion = true
        scene.motion.reduced_motion = true
        scene.count_round()
        check(scene.best_hand == 29, "best hand: best is 29 after count (prior %d)" % prior)
        check(scene.new_best == (prior == 12), "best hand: new_best flag for prior %d" % prior)
        check(scene.note.contains("New best hand: 29.") == (prior == 12), "best hand: note announces only a new best (prior %d)" % prior)
        scene.queue_free()
        await process_frame


func run() -> void:
    await scenario_old_save()
    await scenario_resume_peg()
    await scenario_resume_discard()
    await scenario_corrupt_round()
    await scenario_record_once()
    await scenario_qa_win_not_recorded()
    await scenario_practice_hint()
    await scenario_best_hand()
    clear_save()
    print("JOURNEY_FAILURES: ", failures)
    quit(0 if failures == 0 else 1)
