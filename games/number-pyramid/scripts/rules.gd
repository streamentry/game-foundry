extends RefCounted
## Bottom 4 integers in [1,9]. Each level above is the sum of the two
## numbers immediately below. Reconstruct bottom numbers from shown
## clues; the 10-cell triangle must satisfy every exact sum.

static func clues(level:Dictionary)->Dictionary:
    var out:Dictionary={}
    for pair in level["clues"]:out[int(pair[0])]=int(pair[1])
    return out

static func blank(level:Dictionary)->Array:
    var out:Array=[0,0,0,0]
    for p in clues(level):
        if int(p)<4:out[int(p)]=int(clues(level)[p])
    return out

static func valid_level(level:Dictionary)->bool:
    if int(level.get("size",-1))!=4 or typeof(level.get("clues"))!=TYPE_ARRAY:return false
    if level["clues"].size()<3:return false
    var found:Dictionary={}
    for pair in level["clues"]:
        if pair.size()!=2:return false
        var p:int=int(pair[0])
        var n:int=int(pair[1])
        if p<0 or p>9 or n<1 or n>72 or found.has(p):return false
        if p<4 and n>9:return false
        found[p]=true
    return true

static func valid_entries(level:Dictionary,raw:Variant)->bool:
    if typeof(raw)!=TYPE_ARRAY or raw.size()!=4:return false
    for i in range(4):
        var v:Variant=raw[i]
        if typeof(v) not in [TYPE_INT,TYPE_FLOAT]:return false
        var n:float=float(v)
        if not is_finite(n) or floorf(n)!=n or n<0.0 or n>9.0:return false
    for p in clues(level):
        if int(p)<4 and int(raw[int(p)])!=int(clues(level)[p]):return false
    return true

static func values(entries:Array)->Array:
    if entries.size()!=4:return []
    var out:Array=entries.duplicate()
    out.append(int(out[0])+int(out[1]))
    out.append(int(out[1])+int(out[2]))
    out.append(int(out[2])+int(out[3]))
    out.append(int(out[4])+int(out[5]))
    out.append(int(out[5])+int(out[6]))
    out.append(int(out[7])+int(out[8]))
    return out

static func complete(level:Dictionary,entries:Array)->bool:
    if not valid_entries(level,entries) or entries.has(0):return false
    var all:Array=values(entries)
    for p in clues(level):
        if int(all[int(p)])!=int(clues(level)[p]):return false
    return true

## Where each upper stone sits, for the feedback text (same wording as hints.gd).
const PLACES:Dictionary={
    4:"left stone of the middle row",
    5:"middle stone of the middle row",
    6:"right stone of the middle row",
    7:"left stone of the upper row",
    8:"right stone of the upper row",
    9:"top stone",
}
## Bottom stones each upper stone is computed from (see values()).
const DEPENDS:Dictionary={
    4:[0,1],
    5:[1,2],
    6:[2,3],
    7:[0,1,2],
    8:[1,2,3],
    9:[0,1,2,3],
}

## One entry per printed clue on an upper stone (pos>=4), sorted by pos.
## computed is the sum from the player's stones, or -1 while a stone it needs is empty.
## state: "open" (-1), "match" (computed == printed) or "mismatch".
static func clue_report(level:Dictionary,entries:Array)->Array:
    var printed:Dictionary=clues(level)
    var all:Array=values(entries)
    var out:Array=[]
    for pos in range(4,10):
        if not printed.has(pos):continue
        var computed:int=-1
        if not all.is_empty() and _filled(entries,DEPENDS[pos]):
            computed=int(all[pos])
        var state:String="open"
        if computed>=0:
            state="match" if computed==int(printed[pos]) else "mismatch"
        out.append({"pos":pos,"printed":int(printed[pos]),"computed":computed,"state":state})
    return out

static func _filled(entries:Array,stones:Array)->bool:
    for i in stones:
        if int(entries[int(i)])==0:return false
    return true

## Names the lowest-position clue that disagrees with the player's stones, or "".
static func first_mismatch_text(level:Dictionary,entries:Array)->String:
    for item in clue_report(level,entries):
        if str(item["state"])=="mismatch":
            return _t("The printed %d on the %s: your stones make %d.") % [
                int(item["printed"]), _t(PLACES[int(item["pos"])]), int(item["computed"])]
    return ""

## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text:String)->String:
    return str(TranslationServer.translate(text))

static func status(level:Dictionary,entries:Array)->String:
    if complete(level,entries):return _t("All ten sums match every printed clue!")
    var filled:int=0
    for n in entries:
        if int(n)>0:filled+=1
    return _t("Bottom %d/4. Every higher number is the sum of two below.")%filled

static func count_solutions(level:Dictionary,limit:int=2)->int:
    if not valid_level(level):return 0
    var matches:int=0
    var fixed:Dictionary=clues(level)
    for a in range(1,10):
        for b in range(1,10):
            for c in range(1,10):
                for d in range(1,10):
                    var state:Array=[a,b,c,d]
                    var all:Array=values(state)
                    var okay:bool=true
                    for p in fixed:
                        if int(all[int(p)])!=int(fixed[p]):
                            okay=false
                            break
                    if okay:
                        matches+=1
                        if matches>=limit:return matches
    return matches
