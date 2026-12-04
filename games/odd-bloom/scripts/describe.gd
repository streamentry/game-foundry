extends RefCounted
## Plain-English descriptions of flowers: the sentence that names the difference once a
## flower is found, and the card words a screen reader reads. Pure: no UI, no state.
## Every sentence goes through the game's string table (_t).

const Factory = preload("res://scripts/pattern_factory.gd")


## The English words for one feature value, e.g. "two rings" or "a cross centre".
static func value_text(field: String, value: int) -> String:
    match field:
        "petals":
            return _t("%d petals") % value
        "rings":
            return _t("one ring") if value == 1 else _t("two rings")
        "leaves":
            if value == 0:
                return _t("no leaves")
            return _t("1 leaf") if value == 1 else _t("%d leaves") % value
        "style":
            return _t("round petals") if value == 0 else _t("pointed petals")
        "mark":
            return _t("a dot centre") if value == 0 else _t("a cross centre")
    return str(value)


## The feature in which the odd flower differs from the others, with both values and one
## sentence for the player. Empty fields when no difference is found.
static func difference(board: Dictionary) -> Dictionary:
    var cards: Array = board.get("cards", [])
    var answer: int = int(board.get("answer", -1))
    if cards.size() < 2 or answer < 0 or answer >= cards.size():
        return _none()
    var other: int = 0 if answer != 0 else 1
    for field in Factory.FIELDS:
        var odd: int = int(cards[answer].get(field))
        var usual: int = int(cards[other].get(field))
        if odd != usual:
            var text: String = _t("Flower %d has %s; the others have %s.") % [
                answer + 1, value_text(field, odd), value_text(field, usual)]
            return {"field": field, "odd": odd, "usual": usual, "text": text}
    return _none()


## One flower in words, e.g. "6 round petals, two rings, 1 leaf, a dot centre".
static func card_words(motif: Dictionary) -> String:
    var petals: int = int(motif.get("petals", 0))
    var shape_text: String = _t("%d pointed petals") if int(motif.get("style", 0)) == 1 else _t("%d round petals")
    var parts := PackedStringArray()
    parts.append(shape_text % petals)
    parts.append(value_text("rings", int(motif.get("rings", 1))))
    parts.append(value_text("leaves", int(motif.get("leaves", 0))))
    parts.append(value_text("mark", int(motif.get("mark", 0))))
    return ", ".join(parts)


static func _none() -> Dictionary:
    return {"field": "", "odd": 0, "usual": 0, "text": ""}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
