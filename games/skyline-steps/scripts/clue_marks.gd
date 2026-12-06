extends RefCounted
## Which edge clues are already satisfied, and how each clue reads (pure, no nodes).
## A clue counts as matched only when its whole line is filled, has no repeated height
## and shows exactly the clued number of buildings from that edge. A full line that is
## wrong gets no mark. Brackets are the shape cue; colour is never the only signal.

const Rules = preload("res://scripts/rules.gd")
const SIZE: int = 4
const EDGES: Array = ["top", "bottom", "left", "right"]
## Index of each edge in level["side"].
const SIDE_INDEX: Dictionary = {"top": 0, "bottom": 1, "left": 2, "right": 3}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Keys "top0".."top3", "bottom0".."bottom3", "left0".."left3", "right0".."right3".
static func matched(level: Dictionary, entries: Array) -> Dictionary:
    var result: Dictionary = {}
    for edge in EDGES:
        for index in range(SIZE):
            result["%s%d" % [edge, index]] = _matched_edge(level, entries, edge, index)
    return result


static func edge_clue(level: Dictionary, edge: String, index: int) -> int:
    return int(level["side"][SIDE_INDEX[edge]][index])


static func clue_text(clue: int, is_matched: bool) -> String:
    if clue <= 0:
        return "–"
    return "[%d]" % clue if is_matched else str(clue)


## Spoken name for a clue. `index` is zero-based, like the keys above.
static func clue_name(edge: String, index: int, clue: int, is_matched: bool) -> String:
    var line_word: String = _t("row") if edge == "left" or edge == "right" else _t("column")
    var place: String = _t(edge)
    var number: int = index + 1
    if clue <= 0:
        return _t("No clue from the %s of %s %d") % [place, line_word, number]
    var count: String = _t("1 building") if clue == 1 else (_t("%d buildings") % clue)
    var state: String = _t("matched") if is_matched else _t("not matched yet")
    return _t("Clue: %s visible from the %s of %s %d, %s") % [count, place, line_word, number, state]


static func _matched_edge(level: Dictionary, entries: Array, edge: String, index: int) -> bool:
    var clue: int = edge_clue(level, edge, index)
    if clue <= 0:
        return false
    var line: Array = _edge_line(entries, edge, index)
    var seen: Dictionary = {}
    for value in line:
        if int(value) == 0 or seen.has(int(value)):
            return false
        seen[int(value)] = true
    return Rules.visible_heights(line) == clue


## Heights in the order seen from the edge: nearest building first.
static func _edge_line(entries: Array, edge: String, index: int) -> Array:
    var line: Array = []
    for k in range(SIZE):
        var id: int = k * SIZE + index if edge == "top" or edge == "bottom" else index * SIZE + k
        line.append(int(entries[id]))
    if edge == "bottom" or edge == "right":
        var backward: Array = line.duplicate()
        backward.reverse()
        return backward
    return line
