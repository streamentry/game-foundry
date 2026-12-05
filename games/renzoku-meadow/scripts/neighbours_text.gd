extends RefCounted
## Plain-language neighbour sentence for the selected square. Each on-board neighbour is
## named as "bar" (the two numbers differ by one) or "no bar" (they must not), in the fixed
## order left, right, above, below. Pure: no UI, no scene.

const Rules = preload("res://scripts/rules.gd")


static func sentence(level: Dictionary, cell: int) -> String:
    var row: int = cell / 4
    var col: int = cell % 4
    var options: Array = [
        [col > 0, cell - 1, _t("to the left")],
        [col < 3, cell + 1, _t("to the right")],
        [row > 0, cell - 4, _t("above")],
        [row < 3, cell + 4, _t("below")],
    ]
    var bars: Array = []
    var plain: Array = []
    for option in options:
        if not bool(option[0]):
            continue
        var other: int = int(option[1])
        if Rules.marked(level, mini(cell, other), maxi(cell, other)):
            bars.append(option[2])
        else:
            plain.append(option[2])
    var text: String = _t("Row %d, column %d.") % [row + 1, col + 1]
    if not bars.is_empty():
        text += " " + (_t("Bar %s: differ by one.") % _join(bars, "and"))
    if not plain.is_empty():
        text += " " + (_t("No bar %s: not by one.") % _join(plain, "or"))
    return text


## Joins direction phrases: "X", "X and Y", "X, Y and Z" (or "or" for the final pair).
static func _join(items: Array, final_word: String) -> String:
    if items.size() == 1:
        return str(items[0])
    var head: String = str(items[0])
    for i in range(1, items.size() - 1):
        head = _t("%s, %s") % [head, str(items[i])]
    var pair_key: String = "%s and %s" if final_word == "and" else "%s or %s"
    return _t(pair_key) % [head, str(items[items.size() - 1])]


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
