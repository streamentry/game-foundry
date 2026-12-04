extends SceneTree
const Rec = preload("res://scripts/records.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(Rec.empty() == {"best_meld": 0, "best_deal": 0}, "empty zeros")
    check(Rec.from_save({}) == {"best_meld": 0, "best_deal": 0}, "old save gives zeros")
    check(Rec.from_save({"best_meld": 240.0, "best_deal": 310.0}) == {"best_meld": 240, "best_deal": 310}, "whole floats read as ints")
    check(Rec.from_save({"best_meld": "x", "best_deal": -5}) == {"best_meld": 0, "best_deal": 0}, "string and negative read as zero")
    check(Rec.from_save({"best_meld": 3.5, "best_deal": 0}) == {"best_meld": 0, "best_deal": 0}, "fractional reads as zero")
    check(Rec.from_save({"best_meld": 999999, "best_deal": 100000}) == {"best_meld": 100000, "best_deal": 100000}, "clamps to 100000")

    var original := {"best_meld": 150, "best_deal": 200}
    var snapshot := original.duplicate()
    var updated: Dictionary = Rec.update(original, 240, 180)
    check(original == snapshot, "update does not mutate input")
    check(updated["best_meld"] == 240 and updated["best_deal"] == 200, "update keeps larger values")
    check(updated["new_meld"] == true and updated["new_deal"] == false, "new_meld only when higher")

    var deal_only: Dictionary = Rec.update(original, 150, 250)
    check(deal_only["new_meld"] == false, "equal meld is not new")
    check(deal_only["new_deal"] == true, "higher deal is new")

    var zero_start: Dictionary = Rec.update(Rec.empty(), 0, 0)
    check(zero_start["new_meld"] == false and zero_start["new_deal"] == false, "zero values are never new")

    var both: Dictionary = Rec.update(original, 200, 210)
    check(both["new_meld"] == true and both["new_deal"] == true, "both new when both exceed")

    check(Rec.line(Rec.empty()) == "", "line empty for zeros")
    check(Rec.line({"best_meld": 240, "best_deal": 310}) == "Best meld 240 · Best deal 310", "line exact text")

    check(Rec.news({"new_meld": true, "new_deal": true}) == "New best meld and best deal.", "news both")
    check(Rec.news({"new_meld": true, "new_deal": false}) == "New best meld.", "news meld only")
    check(Rec.news({"new_meld": false, "new_deal": true}) == "New best deal.", "news deal only")
    check(Rec.news({"new_meld": false, "new_deal": false}) == "", "news neither")

    print("Records failures: ", failures)
    quit(0 if failures == 0 else 1)
