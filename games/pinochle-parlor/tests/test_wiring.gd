extends SceneTree
## Scene wiring for the 20261205 run: still-out line, parlor records and the save keys.
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, what: String) -> void:
    if not ok:
        failures += 1
        push_error(what)
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene.set_reduced_motion(true)
    scene.qa_reset(11)
    var before: Dictionary = scene.best.duplicate()
    check(scene.still_out() == "", "no counter while melds are pending")
    scene.score_melds()
    check(scene.still_out() == "", "no counter while the stock has cards")
    var saw_counter := false
    for _t in range(24):
        if scene.finished:
            break
        if scene.stock.is_empty() and not saw_counter:
            var line: String = scene.still_out()
            saw_counter = line.begins_with("Still out: aces ")
            check(scene.table.count_line.visible and scene.table.count_line.text == line, "counter shown on the table")
        var legal = R.legal(scene.hands[0], scene.lead, scene.trump, scene.stock.is_empty())
        scene.human(legal[0])
    check(saw_counter, "counter appears once the stock is empty")
    check(scene.finished, "deal finished")
    check(scene.still_out() == "" and not scene.table.count_line.visible, "counter hidden after the deal")
    check(scene.best["best_deal"] == maxi(before["best_deal"], scene.totals[0]), "deal updates best deal")
    check(scene.best["best_meld"] == maxi(before["best_meld"], scene.melds[0]), "deal updates best meld")
    var saved: Dictionary = scene.read_data()
    check(int(saved.get("best_deal", -1)) == scene.best["best_deal"], "best deal saved")
    var again = load("res://scenes/main.tscn").instantiate()
    root.add_child(again)
    await process_frame
    check(again.best == scene.best, "records restored on relaunch")
    # An old save without record keys loads with zero records.
    var old: Dictionary = saved.duplicate()
    old.erase("best_meld")
    old.erase("best_deal")
    scene.save_data(old)
    var third = load("res://scenes/main.tscn").instantiate()
    root.add_child(third)
    await process_frame
    check(third.best["best_meld"] == 0 and third.best["best_deal"] == 0, "old save loads with empty records")
    check(third.deals == scene.deals, "old save keeps deal count")
    print("Wiring failures: ", failures)
    quit(0 if failures == 0 else 1)
