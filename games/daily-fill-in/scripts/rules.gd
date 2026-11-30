extends RefCounted
const SLOTS = [[10,11,12,13,14],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]]
const LEVELS = [{"words":["APPLE","EMPTY","GRAIN","STEEL"],"given":"P","answer":["APPLE","GRAIN","EMPTY","STEEL"]},{"words":["AMBER","LABEL","PLATE","WORLD"],"given":"M","answer":["AMBER","PLATE","LABEL","WORLD"]},{"words":["ANGLE","CREAM","SIGHT","SMALL"],"given":"N","answer":["ANGLE","SMALL","SIGHT","CREAM"]},{"words":["BAKER","NOBLE","PARTY","TOKEN"],"given":"A","answer":["BAKER","NOBLE","TOKEN","PARTY"]},{"words":["BERRY","FABLE","ROYAL","WORLD"],"given":"E","answer":["BERRY","FABLE","WORLD","ROYAL"]},{"words":["BLACK","BOARD","NOBLE","TOKEN"],"given":"L","answer":["BLACK","NOBLE","BOARD","TOKEN"]},{"words":["BLOOM","LEMON","ROBIN","TROUT"],"given":"L","answer":["BLOOM","ROBIN","TROUT","LEMON"]},{"words":["BOARD","HEDGE","ORBIT","SPACE"],"given":"O","answer":["BOARD","ORBIT","SPACE","HEDGE"]},{"words":["BAKER","BRICK","ELBOW","QUIET"],"given":"R","answer":["BRICK","ELBOW","QUIET","BAKER"]},{"words":["BREAD","ORBIT","RADIO","WHEEL"],"given":"R","answer":["BREAD","ORBIT","WHEEL","RADIO"]},{"words":["BIRCH","CEDAR","MODEL","YACHT"],"given":"E","answer":["CEDAR","YACHT","MODEL","BIRCH"]},{"words":["CHAIR","WEAVE","WORLD","YACHT"],"given":"H","answer":["CHAIR","YACHT","WEAVE","WORLD"]},{"words":["CHARM","LEMON","TRAIN","YACHT"],"given":"H","answer":["CHARM","YACHT","TRAIN","LEMON"]},{"words":["CHEST","OTTER","YACHT","YIELD"],"given":"H","answer":["CHEST","YACHT","YIELD","OTTER"]},{"words":["CLOUD","MODEL","STORE","YACHT"],"given":"L","answer":["CLOUD","YACHT","STORE","MODEL"]},{"words":["COAST","MATCH","REACH","YACHT"],"given":"O","answer":["COAST","YACHT","REACH","MATCH"]},{"words":["CORAL","HORSE","JOLLY","YACHT"],"given":"O","answer":["CORAL","YACHT","HORSE","JOLLY"]},{"words":["CRANE","SCALE","THEME","YACHT"],"given":"R","answer":["CRANE","YACHT","SCALE","THEME"]},{"words":["BREAD","CREAM","LEMON","YACHT"],"given":"R","answer":["CREAM","YACHT","BREAD","LEMON"]},{"words":["CLOUD","CROWN","LINEN","YACHT"],"given":"R","answer":["CROWN","YACHT","CLOUD","LINEN"]},{"words":["DANCE","MODEL","OCEAN","RANCH"],"given":"A","answer":["DANCE","MODEL","RANCH","OCEAN"]},{"words":["DELTA","HEDGE","ROAST","RULER"],"given":"E","answer":["DELTA","HEDGE","RULER","ROAST"]},{"words":["DREAM","LEMON","MODEL","QUEEN"],"given":"R","answer":["DREAM","MODEL","QUEEN","LEMON"]},{"words":["ELBOW","ORBIT","POWER","WHEAT"],"given":"L","answer":["ELBOW","WHEAT","ORBIT","POWER"]}]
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
