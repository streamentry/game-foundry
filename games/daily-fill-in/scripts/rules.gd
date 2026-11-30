extends RefCounted
const SLOTS = [[10,11,12,13,14],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]]
const LEVELS = [{"words":["APPLE","BLACK","BREAD","EMPTY"],"given":"P","answer":["APPLE","BLACK","EMPTY","BREAD"]},{"words":["APPLE","BLACK","CHEST","EMPTY"],"given":"P","answer":["APPLE","BLACK","EMPTY","CHEST"]},{"words":["APPLE","BLACK","CREAM","EMPTY"],"given":"P","answer":["APPLE","BLACK","EMPTY","CREAM"]},{"words":["APPLE","BLACK","DREAM","EMPTY"],"given":"P","answer":["APPLE","BLACK","EMPTY","DREAM"]},{"words":["APPLE","BLACK","EMPTY","FIELD"],"given":"P","answer":["APPLE","BLACK","EMPTY","FIELD"]},{"words":["APPLE","BLACK","EMPTY","GREEN"],"given":"P","answer":["APPLE","BLACK","EMPTY","GREEN"]},{"words":["APPLE","BLACK","EMPTY","OCEAN"],"given":"P","answer":["APPLE","BLACK","EMPTY","OCEAN"]},{"words":["APPLE","BLACK","EMPTY","PRESS"],"given":"P","answer":["APPLE","BLACK","EMPTY","PRESS"]},{"words":["APPLE","BLACK","EMPTY","QUEEN"],"given":"P","answer":["APPLE","BLACK","EMPTY","QUEEN"]},{"words":["APPLE","BLACK","EMPTY","SCENE"],"given":"P","answer":["APPLE","BLACK","EMPTY","SCENE"]},{"words":["APPLE","BLACK","EMPTY","SCENT"],"given":"P","answer":["APPLE","BLACK","EMPTY","SCENT"]},{"words":["APPLE","BLACK","EMPTY","SHEEP"],"given":"P","answer":["APPLE","BLACK","EMPTY","SHEEP"]},{"words":["APPLE","BLACK","EMPTY","SHELF"],"given":"P","answer":["APPLE","BLACK","EMPTY","SHELF"]},{"words":["APPLE","BLACK","EMPTY","SHELL"],"given":"P","answer":["APPLE","BLACK","EMPTY","SHELL"]},{"words":["APPLE","BLACK","EMPTY","SLEEP"],"given":"P","answer":["APPLE","BLACK","EMPTY","SLEEP"]},{"words":["APPLE","BLACK","EMPTY","STEAM"],"given":"P","answer":["APPLE","BLACK","EMPTY","STEAM"]},{"words":["APPLE","BLACK","EMPTY","STEEL"],"given":"P","answer":["APPLE","BLACK","EMPTY","STEEL"]},{"words":["APPLE","BLACK","EMPTY","THEME"],"given":"P","answer":["APPLE","BLACK","EMPTY","THEME"]},{"words":["APPLE","BLACK","EMPTY","TREAT"],"given":"P","answer":["APPLE","BLACK","EMPTY","TREAT"]},{"words":["APPLE","BLACK","EMPTY","WHEAT"],"given":"P","answer":["APPLE","BLACK","EMPTY","WHEAT"]},{"words":["APPLE","BLACK","EMPTY","WHEEL"],"given":"P","answer":["APPLE","BLACK","EMPTY","WHEEL"]},{"words":["APPLE","BLACK","EMPTY","YIELD"],"given":"P","answer":["APPLE","BLACK","EMPTY","YIELD"]},{"words":["APPLE","BLACK","BREAD","MAPLE"],"given":"P","answer":["APPLE","BLACK","MAPLE","BREAD"]},{"words":["APPLE","BLACK","CHEST","MAPLE"],"given":"P","answer":["APPLE","BLACK","MAPLE","CHEST"]}]
static func blank() -> Array:
    return [-1,-1,-1,-1]
static func board(level: Dictionary, placed: Array) -> Array:
    if placed.size() != 4:
        return []
    var b: Array = []
    b.resize(25)
    b.fill("")
    b[11] = level["given"]
    var used: Array = []
    for k in range(4):
        var x = placed[k]
        if not (x is int or x is float) or x != int(x) or x < -1 or x >= 4:
            return []
        var ix = int(x)
        if ix == -1:
            continue
        if ix in used:
            return []
        used.append(ix)
        var w: String = level["words"][ix]
        for j in range(5):
            var p = SLOTS[k][j]
            if b[p] != "" and b[p] != w[j]:
                return []
            b[p] = w[j]
    return b
static func complete(level: Dictionary, placed: Array) -> bool:
    return not (-1 in placed) and board(level,placed).size() == 25
static func count(level: Dictionary, partial: Array = []) -> int:
    if partial.size() == 4:
        return 1 if complete(level,partial) else 0
    var n = 0
    for i in range(4):
        if i in partial:
            continue
        var a = partial + [i]
        var p = a.duplicate()
        while p.size() < 4:
            p.append(-1)
        if not board(level,p).is_empty():
            n += count(level,a)
    return n
