extends RefCounted
## Arrange 3 or 4 rows from the shown cards so row n equals column n.
## Each card is used at most once; some levels show a card that is not needed.
## Correctness is symmetry, not a reference-array match.

static func blank(level:Dictionary)->Array:
    var out:Array=[]
    for i in int(level.get("size",0)):
        out.append(0)
    return out

static func valid_level(level:Dictionary)->bool:
    var size:int=int(level.get("size",-1))
    if size<3 or size>4 or typeof(level.get("words"))!=TYPE_ARRAY:return false
    var cards:Array=level["words"]
    if cards.size()<size or cards.size()>6:return false
    var seen:Dictionary={}
    for word in cards:
        var w:String=str(word)
        if w.length()!=size or w!=w.to_upper() or seen.has(w):return false
        seen[w]=true
    return true

static func valid_entries(level:Dictionary,raw:Variant)->bool:
    var size:int=int(level.get("size",0))
    if typeof(raw)!=TYPE_ARRAY or raw.size()!=size:return false
    var card_count:int=level["words"].size()
    var used:Dictionary={}
    var seen_blank:bool=false
    for v in raw:
        if typeof(v) not in [TYPE_INT,TYPE_FLOAT]:return false
        var n:float=float(v)
        if not is_finite(n) or floorf(n)!=n or n<0.0 or n>float(card_count):return false
        if n==0:
            seen_blank=true
        else:
            if seen_blank or used.has(int(n)):return false
            used[int(n)]=true
    return true

static func complete(level:Dictionary,entries:Array)->bool:
    if not valid_entries(level,entries) or entries.has(0):return false
    var rows:Array=[]
    for id in entries:
        rows.append(str(level["words"][int(id)-1]))
    for c in range(rows.size()):
        var vertical:String=""
        for row in rows:
            vertical+=str(row)[c]
        if vertical!=str(rows[c]):
            return false
    return true

static func status(level:Dictionary,entries:Array)->String:
    if complete(level,entries):return str(TranslationServer.translate("Rows and columns spell the same words. Square complete!"))
    if not valid_entries(level,entries):return str(TranslationServer.translate("Choose each word once, from top row to bottom row."))
    return str(TranslationServer.translate("Arrange the words: every column must match its row."))

static func options(level:Dictionary,entries:Array)->Array:
    var out:Array=[]
    for i in range(1,level["words"].size()+1):
        if not entries.has(i):out.append(i)
    return out

static func count_solutions(level:Dictionary,limit:int=2)->int:
    if not valid_level(level):return 0
    var out:Dictionary={"count":0}
    _search(level,blank(level),0,out,limit)
    return int(out["count"])

static func _search(level:Dictionary,state:Array,depth:int,out:Dictionary,limit:int)->void:
    if int(out["count"])>=limit:return
    if depth==int(level["size"]):
        if complete(level,state):out["count"]=int(out["count"])+1
        return
    for id in options(level,state):
        state[depth]=id
        _search(level,state,depth+1,out,limit)
        state[depth]=0
        if int(out["count"])>=limit:return
