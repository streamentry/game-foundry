extends SceneTree
const R = preload("res://scripts/rules.gd")
const Table = preload("res://scripts/table.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func line_points(line: String) -> int:
    var idx := line.rfind("·")
    if idx == -1:
        return -1
    return line.substr(idx + 1).strip_edges().to_int()
func _initialize() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261205
    var agreement_mismatches := 0
    var first_mismatch := ""
    var points_sum_bad := 0
    var long_lines := 0
    for iteration in 2000:
        var deck: Array = R.deck()
        for i in range(deck.size() - 1, 0, -1):
            var j := rng.randi_range(0, i)
            var tmp = deck[i]
            deck[i] = deck[j]
            deck[j] = tmp
        var hand: Array = deck.slice(0, 12)
        var trump := rng.randi_range(0, 3)
        var result: Dictionary = R.meld(hand, trump)
        var points: int = result["points"]
        var lines: Array = result["lines"]
        var members: Array = Table.meld_members(hand, trump)
        if (points > 0) != (not members.is_empty()):
            agreement_mismatches += 1
            if first_mismatch == "":
                first_mismatch = "hand=%s trump=%d points=%d members=%s" % [str(hand), trump, points, str(members)]
        var summed := 0
        for line in lines:
            var text: String = line
            if text.length() > 40:
                long_lines += 1
            var value := line_points(text)
            if value < 0:
                points_sum_bad += 1
            summed += value
        if summed != points:
            points_sum_bad += 1
    check(agreement_mismatches == 0, "meld/meld_members agreement: %d mismatches, first: %s" % [agreement_mismatches, first_mismatch])
    check(points_sum_bad == 0, "line point values sum to meld points (%d bad)" % points_sum_bad)
    check(long_lines == 0, "meld lines longer than 40 characters: %d" % long_lines)
    var jd: Array = R.meld([14, 40], 0)["lines"]
    check(jd.size() > 0 and "J diamonds" in str(jd[0]), "pinochle line names J diamonds")
    var royal: Array = R.meld([4, 6], 0)["lines"]
    check(royal.size() > 0 and "Royal" in str(royal[0]), "royal marriage line says Royal")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
