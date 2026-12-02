extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
# High-volume variant: counts every failure but only logs the first few.
func note_failure(description: String) -> void:
    failures += 1
    if failures <= 10:
        push_error(description)
# Decodes index (base 6) into n faces 1..6.
func roll_from_index(index: int, n: int) -> Array:
    var dice: Array = []
    var x: int = index
    for _k in range(n):
        dice.append(x % 6 + 1)
        x = x / 6
    return dice
func _initialize() -> void:
    var started := Time.get_ticks_msec()
    # 1. Exhaustive bust counts and has_score / best agreement for n = 1..6.
    for n in range(1, 7):
        var total := 1
        for _k in range(n):
            total *= 6
        var busts := 0
        for i in range(total):
            var dice := roll_from_index(i, n)
            var scores_ok: bool = R.has_score(dice)
            if not scores_ok:
                busts += 1
            var best_positive: bool = R.best(dice)["score"] > 0
            if scores_ok != best_positive:
                note_failure("has_score disagrees with best for %s" % str(dice))
        check(busts == R.BUST_COUNTS[n], "bust count n=%d: got %d expected %d" % [n, busts, R.BUST_COUNTS[n]])
    # 2. Scoring soundness on a deterministic sample of 6-dice rolls.
    var sampled := 0
    for i in range(46656):
        if i % 7 != 0:
            continue
        var dice := roll_from_index(i, 6)
        sampled += 1
        for m in range(1, 64):
            var sub: Array = R.subset(dice, m)
            var s: int = R.score(sub)
            if s < 0 or s % 50 != 0:
                note_failure("score not a non-negative multiple of 50: %s -> %d" % [str(sub), s])
            if s > 0:
                var is_exception: bool = sub.size() == 6 and s == 1500
                if not is_exception:
                    for f in [2, 3, 4, 6]:
                        var c := 0
                        for v in sub:
                            if v == f:
                                c += 1
                        if c != 0 and c < 3:
                            note_failure("non-scoring face %d scored in %s" % [f, str(sub)])
    check(sampled == 6666, "sample size: got %d expected 6666" % sampled)
    print("Elapsed ms: ", Time.get_ticks_msec() - started)
    print("Failures: ", failures)
    quit(0 if failures == 0 else 1)
