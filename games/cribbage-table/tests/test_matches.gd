extends SceneTree
## Twenty seeded full matches to 121 through the real scene (G2: no soft-lock).
## Reduce motion is on so the show completes instantly.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"
var failures := 0


func check(ok: bool, what: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    var finished := 0
    for m in range(20):
        scene.qa_reset(1000 + m)
        scene.reduced_motion = true
        scene.motion.reduced_motion = true
        var guard := 0
        while scene.phase != "finished" and guard < 400:
            guard += 1
            match scene.phase:
                "discard":
                    scene.pick(scene.hands[0][0])
                    scene.pick(scene.hands[0][1])
                    scene.discard()
                "peg":
                    var cards: Array = R.legal(scene.hands[0], scene.total)
                    if scene.turn != 0 or cards.is_empty():
                        check(false, "match %d stalled in pegging" % m)
                        break
                    scene.human_play(cards[0])
                "counted":
                    scene.deal()
        # Let the win sheet's timer fire while the scene is alive, then close it.
        # (Two frames, so the shared kit's deferred text styling runs before the sheet is freed.)
        await create_timer(0.05).timeout
        await process_frame
        await process_frame
        scene.sheets.close_sheets()
        if scene.phase == "finished":
            finished += 1
            check(scene.winner() >= 0, "match %d finished without a winner" % m)
        else:
            check(false, "match %d did not finish (phase %s)" % [m, scene.phase])
            break
    check(finished == 20, "finished %d of 20 matches" % finished)
    scene.sheets.close_sheets()
    scene.queue_free()
    await create_timer(0.1).timeout
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    print("MATCH_FAILURES: ", failures, " finished=", finished)
    quit(0 if failures == 0 else 1)
