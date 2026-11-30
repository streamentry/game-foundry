extends RefCounted
## Pure hint logic for Odd Bloom (contract in hint_log.gd).
## One step is choosing the odd flower. A wrong choice stays marked on the board, so the
## first press points at it as a "mistake" (once per board). After that, the nudge
## highlights the half of the grid that holds the odd flower and names the feature that
## differs, read from the round's cards. The reveal is that one tap.

const Factory = preload("res://scripts/pattern_factory.gd")
const FEATURE_WORDS := {
    "petals": "petal count",
    "rings": "rings in the center",
    "leaves": "number of leaves",
    "style": "petal shape",
    "mark": "center mark",
}


## `tried` is the list of flower indices already chosen this round. `skip_mistake` is
## true once the wrong choice has been pointed out for this board.
@warning_ignore("integer_division")
static func next_hint(level: Dictionary, tried: Array, solved: bool, skip_mistake: bool = false) -> Dictionary:
    if solved:
        return _none(_t("Found. Choose Next blooms, or replay this pattern."))
    var answer: int = int(level["answer"])
    if not skip_mistake:
        for index in tried:
            if int(index) != answer:
                return {"kind": "mistake", "cells": [int(index)], "area": [int(index)],
                    "text": _t("This flower matches the others. Look for the one that does not.")}
    var cards: Array = level["cards"]
    var columns: int = int(level["columns"])
    var count: int = int(level["count"])
    var rows: int = ceili(float(count) / float(columns))
    var top_rows: int = ceili(float(rows) / 2.0)
    var in_top: bool = answer / columns < top_rows
    var area: Array = []
    for i in range(count):
        if (i / columns < top_rows) == in_top:
            area.append(i)
    var other: int = 0 if answer != 0 else 1
    var word := _t("shape")
    for field in Factory.FIELDS:
        if cards[answer].get(field) != cards[other].get(field):
            word = _t(FEATURE_WORDS[field])
            break
    var side: String
    if rows == 2:
        side = _t("top row") if in_top else _t("bottom row")
    else:
        side = _t("top half") if in_top else _t("bottom half")
    return {"kind": "reveal", "cells": [answer], "value": answer, "area": area,
        "text": _t("Compare the %s in the %s. The odd flower is in there. Tap Hint again to see it.") % [word, side],
        "reveal_text": _t("Flower %d is the one with a different %s.") % [answer + 1, word]}


static func _none(text_value: String) -> Dictionary:
    return {"kind": "none", "cells": [], "area": [], "text": text_value}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
