extends RefCounted
## Kuromasu / Kurodoko: black squares cannot share an edge, white
## squares must be orthogonally connected; each numbered white square
## sees EXACTLY the count shown along its own row + column, including
## itself, stopping at a black square or edge. Boards are square, side 4..7.
## Uniqueness of each shipped board is proven offline by
## tools/levelgen/kuromasu-windows.py (exhaustive solver).

const MIN_SIDE:int=4
const MAX_SIDE:int=7

static func side_of(cells:int)->int:
    return int(round(sqrt(float(cells))))

static func clue_map(level:Dictionary)->Dictionary:
    var out:Dictionary={}
    for pair in level["clues"]:
        out[int(pair[0])]=int(pair[1])
    return out

static func blank(level:Dictionary)->Array:
    var side:int=int(level.get("size",4))
    var out:Array=[]
    out.resize(side*side)
    out.fill(0)
    for pair in level["clues"]:
        out[int(pair[0])]=2
    return out

static func valid_level(level:Dictionary)->bool:
    var side:int=int(level.get("size",-1))
    if side<MIN_SIDE or side>MAX_SIDE or typeof(level.get("clues"))!=TYPE_ARRAY or level["clues"].size()<3:
        return false
    var seen:Dictionary={}
    for pair in level["clues"]:
        if typeof(pair)!=TYPE_ARRAY or pair.size()!=2:
            return false
        var p:int=int(pair[0])
        var n:int=int(pair[1])
        if p<0 or p>=side*side or n<1 or n>2*side-1 or seen.has(p):
            return false
        seen[p]=true
    return true

static func valid_entries(level:Dictionary,raw:Variant)->bool:
    var side:int=int(level.get("size",-1))
    if side<MIN_SIDE or side>MAX_SIDE:
        return false
    if typeof(raw)!=TYPE_ARRAY or raw.size()!=side*side:
        return false
    for item in raw:
        if typeof(item) not in [TYPE_INT,TYPE_FLOAT]:
            return false
        var v:float=float(item)
        if not is_finite(v) or floorf(v)!=v or v<0.0 or v>2.0:
            return false
    for p in clue_map(level):
        if int(raw[p])!=2:return false
    return true

static func neighbors(p:int,side:int)->Array:
    var out:Array=[]
    if p>=side:out.append(p-side)
    if p<side*(side-1):out.append(p+side)
    if p%side>0:out.append(p-1)
    if p%side<side-1:out.append(p+1)
    return out

static func no_adjacent_black(entries:Array)->bool:
    var side:int=side_of(entries.size())
    for p in range(entries.size()):
        if int(entries[p])!=1:continue
        for q in neighbors(p,side):
            if int(entries[q])==1:return false
    return true

static func white_connected(entries:Array)->bool:
    var side:int=side_of(entries.size())
    var expected:int=0
    var origin:int=-1
    for p in range(entries.size()):
        if int(entries[p])==2:
            expected+=1
            if origin<0:origin=p
    if expected==0:return false
    var seen:Dictionary={}
    var todo:Array=[origin]
    while not todo.is_empty():
        var p:int=int(todo.pop_back())
        if seen.has(p):continue
        seen[p]=true
        for q in neighbors(p,side):
            if int(entries[q])==2 and not seen.has(q):
                todo.append(q)
    return seen.size()==expected

static func visible(entries:Array,p:int)->int:
    if int(entries[p])!=2:return -1
    var side:int=side_of(entries.size())
    var total:int=entries.size()
    var count:int=1
    for direction in [-side,side,-1,1]:
        var q:int=p+direction
        while q>=0 and q<total:
            if (direction==1 or direction==-1) and int(q/side)!=int(p/side):
                break
            if int(entries[q])!=2:
                break
            count+=1
            q+=direction
    return count

## True when the sight line in one direction is settled: every square passed is
## white and the walk ends at a black square or the board edge (no unknown on the way).
static func _closed_run(entries:Array,p:int,side:int,direction:int)->bool:
    var total:int=entries.size()
    var q:int=p+direction
    while q>=0 and q<total:
        if (direction==1 or direction==-1) and int(q/side)!=int(p/side):
            break
        var value:int=int(entries[q])
        if value==0:return false
        if value==1:return true
        q+=direction
    return true

## A numbered square is done when all four sight lines are closed and the visible
## count already equals its clue. Unknown squares keep it open.
static func clue_done(level:Dictionary,entries:Array,p:int)->bool:
    var clues:Dictionary=clue_map(level)
    if p<0 or p>=entries.size() or not clues.has(p) or int(entries[p])!=2:
        return false
    var side:int=side_of(entries.size())
    for direction in [-side,side,-1,1]:
        if not _closed_run(entries,p,side,direction):
            return false
    return visible(entries,p)==int(clues[p])

static func done_clues(level:Dictionary,entries:Array)->Array:
    var out:Array=[]
    for p in clue_map(level):
        if clue_done(level,entries,int(p)):
            out.append(int(p))
    out.sort()
    return out

static func complete(level:Dictionary,entries:Array)->bool:
    if not valid_entries(level,entries):
        return false
    for value in entries:
        if int(value)==0:return false
    if not no_adjacent_black(entries) or not white_connected(entries):
        return false
    for p in clue_map(level):
        if visible(entries,int(p))!=int(clue_map(level)[p]):
            return false
    return true

## Language-free state of the board: "solved", "touching", "disconnected", "wrong_window"
## or "open". The status text and the status colour both follow from this code.
static func verdict(level:Dictionary,entries:Array)->String:
    if complete(level,entries):
        return "solved"
    if not no_adjacent_black(entries):
        return "touching"
    var has_unknown:bool=false
    for value in entries:
        if int(value)==0:
            has_unknown=true
    if not has_unknown and not white_connected(entries):
        return "disconnected"
    if not has_unknown:
        for p in clue_map(level):
            if visible(entries,int(p))!=int(clue_map(level)[p]):
                return "wrong_window"
    return "open"

static func status(level:Dictionary,entries:Array)->String:
    var code: String = verdict(level,entries)
    if code == "solved":
        return str(TranslationServer.translate("All numbered sight lines agree. The white area connects."))
    if code == "touching":
        return str(TranslationServer.translate("Two black squares touch along an edge."))
    if code == "disconnected":
        return str(TranslationServer.translate("All white squares must remain connected."))
    if code == "wrong_window":
        return str(TranslationServer.translate("One numbered window sees the wrong white-square total."))
    # Neutral: nothing to report. The rules stay in the headline paragraph; the progress line counts decided cells.
    return ""
