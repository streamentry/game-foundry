extends RefCounted
const R = preload("res://scripts/rules.gd")

static func progress(taken: Array) -> Array:
    var bright := _count(taken, ["bright", "rain bright"])
    var brights_done := bright >= 4 or (bright == 3 and not (40 in taken))
    var boar := 0
    for c in [20, 24, 36]:
        if c in taken:
            boar += 1
    var red := _count(taken, ["red poem"])
    var blue := _count(taken, ["blue"])
    var animals := _count(taken, ["animal"])
    var ribbons := _count(taken, ["ribbon", "red poem", "blue"])
    var plain := _count(taken, ["plain"])
    return [
        _entry("Brights", bright, 3, 5, "Rain bright counts from four brights", brights_done),
        _entry("Boar, deer, butterfly", boar, 3, 5, "Peony, clover and maple animals", boar >= 3),
        _entry("Red poetry", red, 3, 5, "Red ribbons of pine, plum and cherry", red >= 3),
        _entry("Blue ribbons", blue, 3, 5, "Blue ribbons of peony, chrysanthemum and maple", blue >= 3),
        _entry("Animals", animals, 5, 1, "One more point for each extra animal", animals >= 5),
        _entry("Ribbons", ribbons, 5, 1, "One more point for each extra ribbon", ribbons >= 5),
        _entry("Plain cards", plain, 10, 1, "One more point for each extra plain card", plain >= 10),
    ]

static func nearest(taken: Array) -> Dictionary:
    var best: Dictionary = {}
    var best_ratio := -1.0
    for entry in progress(taken):
        if entry["done"] or entry["have"] == 0:
            continue
        var ratio := float(entry["have"]) / float(entry["need"])
        if ratio > best_ratio:
            best = entry
            best_ratio = ratio
    return best

static func nearest_text(taken: Array) -> String:
    var near := nearest(taken)
    if near.is_empty():
        return ""
    return "Nearest set: %s, %d of %d" % [near["name"], near["have"], near["need"]]

static func suggest(hand: Array, table: Array) -> Dictionary:
    if hand.is_empty():
        return {}
    var card: int = R.choose_card(hand, table)
    var m: Array = R.matches(card, table)
    var plant: String = R.CARDS[card]["plant"]
    var reason := ""
    if m.is_empty():
        reason = "No card in your hand matches the table. %s will stay on the table for now." % plant
    else:
        var best: int = R.choose_match(card, table)
        reason = "%s captures the %s %s." % [plant, R.CARDS[best]["plant"], _category(best).to_lower()]
    return {"card": card, "reason": reason, "captures": m.size()}

static func _count(taken: Array, kinds: Array) -> int:
    var n := 0
    for c in taken:
        if R.CARDS[c]["kind"] in kinds:
            n += 1
    return n

static func _entry(name: String, have: int, need: int, points: int, detail: String, done: bool) -> Dictionary:
    return {"name": name, "have": have, "need": need, "points": points, "done": done, "detail": detail}

static func _category(c: int) -> String:
    var k: String = R.CARDS[c]["kind"]
    if k == "bright" or k == "rain bright":
        return "Bright"
    if k == "animal":
        return "Animal"
    if k == "plain":
        return "Plain"
    return "Ribbon"
