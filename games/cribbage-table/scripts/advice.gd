extends RefCounted
const R = preload("res://scripts/rules.gd")
const SUIT_WORDS := ["clubs", "diamonds", "hearts", "spades"]
const RANK_WORDS := {1: "Ace", 11: "Jack", 12: "Queen", 13: "King"}


# Returns {"card": int, "reason": String} for the best legal card to peg.
# Card -1 means no legal card. Inputs are never mutated.
static func peg_advice(hand: Array, seq: Array, total: int) -> Dictionary:
    var legal: Array = R.legal(hand, total)
    if legal.is_empty():
        return {"card": -1, "reason": ""}
    var scoring: Array = []
    for c in legal:
        if R.peg_points(seq, c, total) > 0:
            scoring.append(c)
    if not scoring.is_empty():
        var best_scoring: int = scoring[0]
        for c in scoring:
            if _more_points(seq, c, best_scoring, total):
                best_scoring = c
        return {"card": best_scoring, "reason": _scoring_reason(seq, best_scoring, total)}
    var best: int = legal[0]
    for c in legal:
        if _safer(seq, c, best, total):
            best = c
    return {"card": best, "reason": _safe_reason(seq, best, total)}


static func card_words(c: int) -> String:
    var rank_value: int = R.rank(c)
    var rank_text: String = RANK_WORDS.get(rank_value, str(rank_value))
    return rank_text + " of " + SUIT_WORDS[R.suit(c)]


static func _more_points(seq: Array, a: int, b: int, total: int) -> bool:
    var pa: int = R.peg_points(seq, a, total)
    var pb: int = R.peg_points(seq, b, total)
    if pa != pb:
        return pa > pb
    if R.value(a) != R.value(b):
        return R.value(a) < R.value(b)
    return a < b


static func _penalty(seq: Array, c: int, total: int) -> int:
    var t: int = total + R.value(c)
    var p := 0
    if t == 5 or t == 21:
        p += 3
    if seq.is_empty() and R.value(c) == 5:
        p += 2
    return p


static func _safer(seq: Array, a: int, b: int, total: int) -> bool:
    var pa: int = _penalty(seq, a, total)
    var pb: int = _penalty(seq, b, total)
    if pa != pb:
        return pa < pb
    var va: int = R.value(a)
    var vb: int = R.value(b)
    if va != vb:
        # Leading: low card first. Following: dump the high card.
        return va < vb if seq.is_empty() else va > vb
    return a < b


static func _scoring_reason(seq: Array, c: int, total: int) -> String:
    var t: int = total + R.value(c)
    var pts: int = R.peg_points(seq, c, total)
    var head := "makes a run"
    if t == 31:
        head = "makes 31"
    elif t == 15:
        head = "makes fifteen"
    elif not seq.is_empty() and R.rank(seq[seq.size() - 1]) == R.rank(c):
        head = "pairs the last card"
    return head + " for %d" % pts


static func _safe_reason(seq: Array, c: int, total: int) -> String:
    var t: int = total + R.value(c)
    if seq.is_empty() and R.value(c) < 5:
        return "is a safe lead: no ten can make fifteen"
    if t != 5 and t != 21:
        return "keeps the count off 5 and 21"
    return "is the least risky card here"
