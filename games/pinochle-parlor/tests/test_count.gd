extends SceneTree
const C = preload("res://scripts/count.gd")
const R = preload("res://scripts/rules.gd")
var failures = 0

func check(ok: bool, what: String) -> void:
    if not ok:
        push_error(what)
        failures += 1

func _initialize() -> void:
    var d: Array = R.deck()
    var hand0: Array = d.slice(0, 12)
    var hand1: Array = d.slice(12, 24)
    var stock: Array = d.slice(24)

    # 1. Fresh deal: nothing played yet, unseen counts follow from hand0 alone.
    check(C.played(stock, [hand0, hand1], -1) == [], "fresh deal: nothing played")
    var aces_in := 0
    var tens_in := 0
    var clubs_in := 0
    for c in hand0:
        if R.rank(c) == 5:
            aces_in += 1
        if R.rank(c) == 4:
            tens_in += 1
        if R.suit(c) == 0:
            clubs_in += 1
    var u0: Dictionary = C.unseen(hand0, [], 0)
    check(u0["aces"] == 8 - aces_in, "fresh: aces = 8 - aces in hand")
    check(u0["tens"] == 8 - tens_in, "fresh: tens = 8 - tens in hand")
    check(u0["trumps"] == 12 - clubs_in, "fresh: trumps = 12 - trumps in hand")

    # 2. Everything played: nothing unseen.
    check(C.unseen([], R.deck(), 0) == {"aces": 0, "tens": 0, "trumps": 0}, "all played: all zeros")

    # 3a. Lead card is excluded from played.
    var stock3: Array = d.slice(25)
    var hands3: Array = [d.slice(0, 12), d.slice(12, 15)]
    var expected3: Array = []
    for c in range(15, 24):
        expected3.append(c)
    check(C.played(stock3, hands3, 24) == expected3, "lead excluded from played")

    # 3b. extra_seen reduces unseen count (aces 10 and 11 are the clubs ace pair).
    check(C.unseen([], [], 0)["aces"] == 8, "no extra: 8 aces unseen")
    check(C.unseen([], [], 0, [10, 11])["aces"] == 6, "extra_seen reduces aces")

    # 4. Inputs are not mutated.
    var h: Array = [0, 0, 11, 11, 30]
    var p: Array = [11, 12]
    var st: Array = [1, 2]
    var hb: Array = h.duplicate()
    var pb: Array = p.duplicate()
    var sb: Array = st.duplicate()
    C.unseen(h, p, 3, [5])
    C.played(st, [h, p], 7)
    check(h == hb, "unseen/played do not mutate hand")
    check(p == pb, "unseen/played do not mutate played")
    check(st == sb, "played does not mutate stock")

    # 5. Duplicates do not double count or go negative.
    var dup: Dictionary = C.unseen([11, 11, 11], [11, 11, 11], 0)
    check(dup["aces"] == 7, "duplicates: aces counted by id")
    check(dup["tens"] == 8, "duplicates: tens counted by id")
    check(dup["trumps"] == 11, "duplicates: trumps counted by id")
    check(dup["aces"] >= 0 and dup["tens"] >= 0 and dup["trumps"] >= 0, "duplicates: no negative counts")

    # 6. Exact line text.
    check(C.line({"aces": 5, "tens": 6, "trumps": 9}) == "Still out: aces 5 · tens 6 · trumps 9", "line text exact")

    # 7. Random property check.
    var rng := RandomNumberGenerator.new()
    rng.seed = 99
    for it in range(500):
        var sh: Array = R.deck()
        for i in range(47, 0, -1):
            var j := rng.randi_range(0, i)
            var tmp = sh[i]
            sh[i] = sh[j]
            sh[j] = tmp
        var k := rng.randi_range(0, 12)
        var r0: Array = sh.slice(0, 12 - k)
        var r1: Array = sh.slice(12, 24 - k)
        var lead: int = sh[24]
        var rest: Array = sh.slice(25)
        var pl: Array = C.played(rest, [r0, r1], lead)
        var disjoint := true
        for c in pl:
            if r0.has(c) or r1.has(c) or c == lead:
                disjoint = false
        check(disjoint, "random: played disjoint from hands and lead (iter %d)" % it)
        check(pl.size() + rest.size() + r0.size() + r1.size() + 1 == 48, "random: cards sum to 48 (iter %d)" % it)
        check(pl.size() == 2 * k, "random: played size is 2k (iter %d)" % it)

    print("Count failures: %d" % failures)
    quit(0 if failures == 0 else 1)
