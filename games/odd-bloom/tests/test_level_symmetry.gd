extends SceneTree
## No two rounds are the same (QA checklist L3). Odd Bloom's flowers are not placed on a
## geometry a turn or mirror could change, so the symmetry that applies is the order of the
## cards. A round's key is its multiset of flower patterns plus the pattern of the odd flower
## (which one is odd is part of the round). The card order and the answer index are left out.
## Duplicates are reported as pairs; levels are generated data and are not edited here.
## Digits are not relabelled: the petal count and leaf count are real values, not symbols.

const Factory = preload("res://scripts/pattern_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _motif_text(motif: Dictionary) -> String:
    var parts := PackedStringArray()
    for field in Factory.FIELDS:
        parts.append(str(motif[field]))
    return ",".join(parts)


func _key(level: Dictionary) -> String:
    var texts := PackedStringArray()
    for card in level["cards"]:
        texts.append(_motif_text(card))
    texts.sort()
    var odd: Dictionary = level["cards"][int(level["answer"])]
    return "%s|odd:%s" % [";".join(texts), _motif_text(odd)]


## The same round with its cards reversed and the odd index moved must keep its key.
func _reordered(level: Dictionary) -> Dictionary:
    var out: Dictionary = level.duplicate(true)
    var cards: Array = out["cards"]
    cards.reverse()
    out["answer"] = cards.size() - 1 - int(level["answer"])
    return out


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var first_seen := {}
    var duplicates: Array[String] = []
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        expect(Factory.valid(level), "round %d is a valid round" % (i + 1))
        var key := _key(level)
        expect(_key(_reordered(level)) == key, "round %d key is the same after the cards are reordered" % (i + 1))
        if first_seen.has(key):
            duplicates.append("round %d and round %d" % [first_seen[key] + 1, i + 1])
        else:
            first_seen[key] = i

    expect(first_seen.size() == Factory.COUNT, "%d rounds give %d distinct keys" % [Factory.COUNT, first_seen.size()])
    for pair in duplicates:
        push_error("DUPLICATE: " + pair)
    print("rounds checked: %d, distinct keys: %d, duplicate pairs: %s" % [
        Factory.COUNT, first_seen.size(), "none" if duplicates.is_empty() else ", ".join(duplicates)])
    print("Odd Bloom level symmetry: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
