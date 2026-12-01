extends RefCounted
const SLOTS = [[10,11,12,13,14],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]]
const LEVELS = [{"words":["APPLE","EMPTY","GRAIN","STEEL"],"given":"P","answer":["APPLE","GRAIN","EMPTY","STEEL"]},{"words":["AMBER","LABEL","PLATE","WORLD"],"given":"M","answer":["AMBER","PLATE","LABEL","WORLD"]},{"words":["ANGLE","CREAM","SIGHT","SMALL"],"given":"N","answer":["ANGLE","SMALL","SIGHT","CREAM"]},{"words":["BAKER","NOBLE","PARTY","TOKEN"],"given":"A","answer":["BAKER","NOBLE","TOKEN","PARTY"]},{"words":["BERRY","FABLE","ROYAL","WORLD"],"given":"E","answer":["BERRY","FABLE","WORLD","ROYAL"]},{"words":["BLACK","BOARD","NOBLE","TOKEN"],"given":"L","answer":["BLACK","NOBLE","BOARD","TOKEN"]},{"words":["BLOOM","LEMON","ROBIN","TROUT"],"given":"L","answer":["BLOOM","ROBIN","TROUT","LEMON"]},{"words":["BOARD","HEDGE","ORBIT","SPACE"],"given":"O","answer":["BOARD","ORBIT","SPACE","HEDGE"]},{"words":["BAKER","BRICK","ELBOW","QUIET"],"given":"R","answer":["BRICK","ELBOW","QUIET","BAKER"]},{"words":["BREAD","ORBIT","RADIO","WHEEL"],"given":"R","answer":["BREAD","ORBIT","WHEEL","RADIO"]},{"words":["BIRCH","CEDAR","MODEL","YACHT"],"given":"E","answer":["CEDAR","YACHT","MODEL","BIRCH"]},{"words":["CHAIR","WEAVE","WORLD","YACHT"],"given":"H","answer":["CHAIR","YACHT","WEAVE","WORLD"]},{"words":["CHARM","LEMON","TRAIN","YACHT"],"given":"H","answer":["CHARM","YACHT","TRAIN","LEMON"]},{"words":["CHEST","OTTER","YACHT","YIELD"],"given":"H","answer":["CHEST","YACHT","YIELD","OTTER"]},{"words":["CLOUD","MODEL","STORE","YACHT"],"given":"L","answer":["CLOUD","YACHT","STORE","MODEL"]},{"words":["COAST","MATCH","REACH","YACHT"],"given":"O","answer":["COAST","YACHT","REACH","MATCH"]},{"words":["CORAL","HORSE","JOLLY","YACHT"],"given":"O","answer":["CORAL","YACHT","HORSE","JOLLY"]},{"words":["CRANE","SCALE","THEME","YACHT"],"given":"R","answer":["CRANE","YACHT","SCALE","THEME"]},{"words":["BREAD","CREAM","LEMON","YACHT"],"given":"R","answer":["CREAM","YACHT","BREAD","LEMON"]},{"words":["CLOUD","CROWN","LINEN","YACHT"],"given":"R","answer":["CROWN","YACHT","CLOUD","LINEN"]},{"words":["DANCE","MODEL","OCEAN","RANCH"],"given":"A","answer":["DANCE","MODEL","RANCH","OCEAN"]},{"words":["DELTA","HEDGE","ROAST","RULER"],"given":"E","answer":["DELTA","HEDGE","RULER","ROAST"]},{"words":["DREAM","LEMON","MODEL","QUEEN"],"given":"R","answer":["DREAM","MODEL","QUEEN","LEMON"]},{"words":["ELBOW","ORBIT","POWER","WHEAT"],"given":"L","answer":["ELBOW","WHEAT","ORBIT","POWER"]}]
const EDITIONS = [{"words":["AMBER","BIRCH","BOARD","DANCE","HORSE","ROBIN"],"givens":[[1,"I"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["BIRCH","AMBER","DANCE","BOARD","ROBIN","HORSE"]},{"words":["AMBER","CHARM","CROWN","MATCH","NORTH","ORBIT"],"givens":[[1,"H"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["CHARM","ORBIT","NORTH","CROWN","AMBER","MATCH"]},{"words":["EAGLE","EARTH","ENTRY","GRAIN","HONEY","ROAST"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["EARTH","GRAIN","ENTRY","EAGLE","ROAST","HONEY"]},{"words":["EMPTY","ENTRY","PANDA","TONIC","YACHT","YEAST"],"givens":[[1,"M"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["EMPTY","TONIC","YEAST","ENTRY","PANDA","YACHT"]},{"words":["AMBER","HEART","HOTEL","LARGE","TABLE","THEME"],"givens":[[1,"E"],[13,"L"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["HEART","TABLE","LARGE","HOTEL","AMBER","THEME"]},{"words":["BLACK","GRAIN","LABEL","LIGHT","LINEN","TOKEN"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LABEL","GRAIN","TOKEN","LIGHT","BLACK","LINEN"]},{"words":["EMPTY","LARGE","LOTUS","RULER","SPRAY","TULIP"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LARGE","TULIP","SPRAY","LOTUS","RULER","EMPTY"]},{"words":["GRAIN","LASER","LIGHT","RANCH","STAIR","TORCH"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LASER","GRAIN","TORCH","LIGHT","STAIR","RANCH"]},{"words":["LASER","LEMON","MELON","NORTH","RANCH","SOLAR"],"givens":[[1,"A"],[13,"O"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LASER","MELON","NORTH","LEMON","SOLAR","RANCH"]},{"words":["LASER","LOTUS","RULER","SMALL","SOLAR","TRAIL"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LASER","TRAIL","SOLAR","LOTUS","SMALL","RULER"]},{"words":["LASER","LOTUS","RELAY","SPRAY","STAIR","TRAIL"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LASER","TRAIL","SPRAY","LOTUS","STAIR","RELAY"]},{"words":["LASER","LOTUS","RULER","SKILL","SOLAR","TRIAL"],"givens":[[1,"A"],[13,"A"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LASER","TRIAL","SOLAR","LOTUS","SKILL","RULER"]},{"words":["GRACE","LIGHT","LOTUS","SHEEP","TRAIL","TULIP"],"givens":[[1,"I"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LIGHT","TRAIL","SHEEP","LOTUS","GRACE","TULIP"]},{"words":["GRAPE","LIGHT","LOTUS","SLEEP","TRAIL","TULIP"],"givens":[[1,"I"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LIGHT","TRAIL","SLEEP","LOTUS","GRAPE","TULIP"]},{"words":["GUIDE","LIGHT","LOTUS","SHEEP","TRIAL","TULIP"],"givens":[[1,"I"],[13,"A"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["LIGHT","TRIAL","SHEEP","LOTUS","GUIDE","TULIP"]},{"words":["ENTRY","HONEY","MAPLE","MARCH","PLAIN","ROAST"],"givens":[[1,"A"],[13,"S"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["MAPLE","ROAST","HONEY","MARCH","PLAIN","ENTRY"]},{"words":["ENTRY","HONEY","MAPLE","MATCH","PLAIN","TOAST"],"givens":[[1,"A"],[13,"S"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["MAPLE","TOAST","HONEY","MATCH","PLAIN","ENTRY"]},{"words":["CORAL","HOTEL","MATCH","MUSIC","SIGHT","TIGER"],"givens":[[1,"A"],[13,"H"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["MATCH","SIGHT","CORAL","MUSIC","TIGER","HOTEL"]},{"words":["CRANE","DELTA","LARGE","MODEL","MUSIC","SOLAR"],"givens":[[1,"O"],[13,"A"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["MODEL","SOLAR","CRANE","MUSIC","DELTA","LARGE"]},{"words":["AMBER","LARGE","NOBLE","PANEL","PLANT","THEME"],"givens":[[1,"A"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PANEL","AMBER","THEME","PLANT","NOBLE","LARGE"]},{"words":["LUNAR","NOVEL","PANEL","POWER","RULER","WOVEN"],"givens":[[1,"A"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PANEL","WOVEN","RULER","POWER","NOVEL","LUNAR"]},{"words":["AROMA","PAPER","PLANT","PROSE","ROAST","TREAT"],"givens":[[1,"A"],[13,"M"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PAPER","AROMA","TREAT","PLANT","PROSE","ROAST"]},{"words":["LINEN","PANDA","PAPER","PILOT","RANCH","TEACH"],"givens":[[1,"A"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PAPER","LINEN","TEACH","PILOT","PANDA","RANCH"]},{"words":["HOTEL","PAPER","PORCH","PRINT","RAINY","ROYAL"],"givens":[[1,"A"],[13,"N"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PAPER","RAINY","HOTEL","PORCH","PRINT","ROYAL"]},{"words":["HOTEL","PAPER","PILOT","PORCH","RELAY","ROYAL"],"givens":[[1,"A"],[13,"A"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PAPER","RELAY","HOTEL","PORCH","PILOT","ROYAL"]},{"words":["LUNAR","PAPER","PETAL","PLAIN","RULER","TRAIL"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PAPER","TRAIL","LUNAR","PETAL","PLAIN","RULER"]},{"words":["APPLE","LARGE","PASTA","PETAL","SOLAR","TULIP"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PASTA","TULIP","LARGE","PETAL","SOLAR","APPLE"]},{"words":["AROMA","LEARN","LINEN","PEARL","PETAL","THORN"],"givens":[[1,"E"],[13,"R"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PEARL","THORN","LEARN","PETAL","AROMA","LINEN"]},{"words":["AMBER","LARGE","PETAL","PLANT","TABLE","THEME"],"givens":[[1,"E"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PETAL","AMBER","THEME","PLANT","TABLE","LARGE"]},{"words":["LARGE","LASER","PETAL","PILOT","TASTE","THEME"],"givens":[[1,"E"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PETAL","LASER","THEME","PILOT","TASTE","LARGE"]},{"words":["ELBOW","LABEL","PILOT","PRESS","SOLAR","TOWER"],"givens":[[1,"I"],[13,"O"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PILOT","ELBOW","SOLAR","PRESS","LABEL","TOWER"]},{"words":["LEVEL","PILOT","POWER","RELIC","TONIC","WOVEN"],"givens":[[1,"I"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PILOT","WOVEN","RELIC","POWER","LEVEL","TONIC"]},{"words":["ANGLE","EAGLE","PLANT","PRESS","SCENE","THEME"],"givens":[[1,"L"],[13,"L"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PLANT","EAGLE","SCENE","PRESS","ANGLE","THEME"]},{"words":["ANGLE","EAGLE","PLANT","PRESS","SCENT","TREAT"],"givens":[[1,"L"],[13,"L"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PLANT","EAGLE","SCENT","PRESS","ANGLE","TREAT"]},{"words":["ENTRY","HONEY","LEARN","PORCH","PULSE","ROAST"],"givens":[[1,"O"],[13,"R"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PORCH","LEARN","ENTRY","PULSE","ROAST","HONEY"]},{"words":["HOTEL","PAINT","PAPER","PORCH","RAINY","ROYAL"],"givens":[[1,"O"],[13,"N"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PORCH","PAINT","ROYAL","PAPER","RAINY","HOTEL"]},{"words":["HOTEL","PAPER","POINT","PORCH","RAINY","ROYAL"],"givens":[[1,"O"],[13,"N"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["PORCH","POINT","ROYAL","PAPER","RAINY","HOTEL"]},{"words":["AMBER","HORSE","NOBLE","RANCH","ROAST","THEME"],"givens":[[1,"A"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["RANCH","AMBER","THEME","ROAST","NOBLE","HORSE"]},{"words":["LASER","NORTH","RAVEN","REACH","RULER","VISTA"],"givens":[[1,"A"],[13,"E"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["RAVEN","LASER","REACH","RULER","VISTA","NORTH"]},{"words":["GUIDE","RAINY","ROYAL","STRAW","SUGAR","WHEEL"],"givens":[[1,"T"],[13,"D"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["STRAW","GUIDE","ROYAL","SUGAR","RAINY","WHEEL"]},{"words":["ENTRY","LIGHT","PARTY","SUGAR","TASTE","TULIP"],"givens":[[1,"A"],[13,"H"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["TASTE","LIGHT","PARTY","TULIP","SUGAR","ENTRY"]},{"words":["ENTRY","RELAY","SHELL","TASTE","TOWER","WHEAT"],"givens":[[1,"A"],[13,"A"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["TASTE","WHEAT","RELAY","TOWER","SHELL","ENTRY"]},{"words":["AROMA","GLOVE","ROAST","TIGER","TOAST","TREAT"],"givens":[[1,"I"],[13,"M"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["TIGER","AROMA","TREAT","TOAST","GLOVE","ROAST"]},{"words":["AROMA","GLOBE","ROAST","TIGER","TOAST","TREAT"],"givens":[[1,"O"],[13,"B"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["TOAST","GLOBE","ROAST","TIGER","AROMA","TREAT"]},{"words":["GRAIN","NORTH","RANCH","STAIR","WAGON","WISER"],"givens":[[1,"A"],[13,"I"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["WAGON","STAIR","RANCH","WISER","GRAIN","NORTH"]},{"words":["DELTA","NORTH","REACH","SOLAR","WIDEN","WISER"],"givens":[[1,"I"],[13,"A"]],"slots":[[0,1,2,3,4],[10,11,12,13,14],[20,21,22,23,24],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]],"answer":["WIDEN","SOLAR","REACH","WISER","DELTA","NORTH"]}]
static func catalog() -> Array:
    return LEVELS + EDITIONS
static func slots(p: Dictionary) -> Array:
    return p.get("slots",SLOTS)
static func given_cells(p: Dictionary) -> Array:
    return p.get("givens",[[11,p.get("given","")]])
static func blank(p: Dictionary = {}) -> Array:
    var a: Array=[]
    a.resize(slots(p).size())
    a.fill(-1)
    return a
static func board(level: Dictionary, placed: Array) -> Array:
    var sl=slots(level)
    if placed.size()!=sl.size():
        return []
    var b: Array=[]
    b.resize(25)
    b.fill("")
    for entry in given_cells(level):
        b[entry[0]]=entry[1]
    var used: Array=[]
    for k in range(sl.size()):
        var x=placed[k]
        if not (x is int or x is float) or x!=int(x) or x< -1 or x>=level["words"].size():
            return []
        var ix=int(x)
        if ix==-1:
            continue
        if ix in used:
            return []
        used.append(ix)
        var w: String=level["words"][ix]
        for j in range(sl[k].size()):
            var p=sl[k][j]
            if b[p]!="" and b[p]!=w[j]:
                return []
            b[p]=w[j]
    return b
static func complete(level: Dictionary,placed: Array) -> bool:
    return not (-1 in placed) and board(level,placed).size()==25
static func count(level: Dictionary,partial: Array=[]) -> int:
    var a=blank(level)
    for i in range(partial.size()):
        if i>=a.size():
            return 0
        a[i]=partial[i]
    return completions(level,a,1000)
static func completions(level: Dictionary,a: Array,cap: int=2) -> int:
    if cap<=0 or board(level,a).is_empty():
        return 0
    var slot=a.find(-1)
    if slot<0:
        return 1
    var n=0
    for i in range(level["words"].size()):
        if i in a:
            continue
        var next=a.duplicate()
        next[slot]=i
        n+=completions(level,next,cap-n)
        if n>=cap:
            break
    return n
static func fits(level: Dictionary,a: Array,slot: int) -> Array:
    var out: Array=[]
    if slot<0 or slot>=a.size():
        return out
    for i in range(level["words"].size()):
        var next=a.duplicate()
        next[slot]=i
        if not board(level,next).is_empty():
            out.append(i)
    return out
static func hint(level: Dictionary,a: Array) -> Dictionary:
    if complete(level,a):
        return {"kind":"solved"}
    if completions(level,a,1)==0:
        return {"kind":"dead_end"}
    var best=-1
    var options: Array=[]
    for i in range(a.size()):
        if a[i]!=-1:
            continue
        var f=fits(level,a,i)
        if best<0 or f.size()<options.size():
            best=i
            options=f
    if options.size()==1:
        return {"kind":"forced","slot":best,"options":options}
    return {"kind":"inspect","slot":best,"options":options}
