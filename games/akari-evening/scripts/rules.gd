extends RefCounted
## Akari: lamps illuminate their own white square plus unobstructed
## horizontal/vertical rays, walls stop light, no lamps may see each
## other, and each numbered wall needs exactly its adjacent lamp count.
## Blank white squares and X notes may be left unmarked on success.
## Boards are square; the size comes from level["size"] (4 to 7).

const MIN_SIZE:int=3
const MAX_SIZE:int=7

static func size_of(level:Dictionary)->int:
    return int(level.get("size",4))

static func wall_map(level:Dictionary)->Dictionary:
    var out:Dictionary={}
    for pair in level["walls"]:out[int(pair[0])]=int(pair[1])
    return out

static func blank(level:Dictionary)->Array:
    var n:int=size_of(level)
    var entries:Array=[]
    entries.resize(n*n)
    entries.fill(0)
    for pair in level["walls"]:entries[int(pair[0])]=3
    return entries

static func neighbors(p:int,n:int=4)->Array:
    var out:Array=[]
    if p>=n:out.append(p-n)
    if p<n*(n-1):out.append(p+n)
    if p%n>0:out.append(p-1)
    if p%n<n-1:out.append(p+1)
    return out

static func valid_level(level:Dictionary)->bool:
    var n:int=int(level.get("size",-1))
    if n<MIN_SIZE or n>MAX_SIZE or typeof(level.get("walls"))!=TYPE_ARRAY:return false
    if level["walls"].size()<3 or level["walls"].size()>n*n:return false
    var seen:Dictionary={}
    for pair in level["walls"]:
        if pair.size()!=2:return false
        var p:int=int(pair[0])
        var v:int=int(pair[1])
        if p<0 or p>=n*n or v<0 or v>4 or seen.has(p):return false
        seen[p]=true
    return true

static func valid_entries(level:Dictionary,raw:Variant)->bool:
    var n:int=size_of(level)
    if typeof(raw)!=TYPE_ARRAY or raw.size()!=n*n:return false
    var fixed:Dictionary=wall_map(level)
    for i in range(n*n):
        if typeof(raw[i]) not in [TYPE_INT,TYPE_FLOAT]:return false
        var v:float=float(raw[i])
        if not is_finite(v) or floorf(v)!=v:return false
        if fixed.has(i):
            if int(v)!=3:return false
        elif v<0.0 or v>2.0:return false
    return true

static func lamps(entries:Array)->Array:
    var out:Array=[]
    for p in range(entries.size()):
        if int(entries[p])==1:out.append(p)
    return out

static func visible(a:int,b:int,walls:Dictionary,n:int=4)->bool:
    if a==b:return true
    if int(a/n)==int(b/n):
        for p in range(mini(a,b)+1,maxi(a,b)):
            if walls.has(p):return false
        return true
    if a%n==b%n:
        var p:int=mini(a,b)+n
        while p<maxi(a,b):
            if walls.has(p):return false
            p+=n
        return true
    return false

static func no_collision(level:Dictionary,entries:Array)->bool:
    var n:int=size_of(level)
    var placed:Array=lamps(entries)
    var walls:Dictionary=wall_map(level)
    for i in range(placed.size()):
        for j in range(i+1,placed.size()):
            if visible(int(placed[i]),int(placed[j]),walls,n):return false
    return true

static func illuminated(level:Dictionary,entries:Array,p:int)->bool:
    var n:int=size_of(level)
    var walls:Dictionary=wall_map(level)
    if walls.has(p):return false
    for lamp in lamps(entries):
        if visible(p,int(lamp),walls,n):return true
    return false

static func complete(level:Dictionary,entries:Array)->bool:
    if not valid_entries(level,entries) or not no_collision(level,entries):return false
    var n:int=size_of(level)
    var walls:Dictionary=wall_map(level)
    for p in range(n*n):
        if not walls.has(p) and not illuminated(level,entries,p):return false
    for p in walls:
        var total:int=0
        for q in neighbors(int(p),n):
            if int(entries[q])==1:total+=1
        if total!=int(walls[p]):return false
    return true

static func status(level:Dictionary,entries:Array)->String:
    if complete(level,entries):return str(TranslationServer.translate("All white squares lit, and no lamps see each other."))
    if not no_collision(level,entries):return str(TranslationServer.translate("Two lamps see each other. Put a wall or move one lamp."))
    var n:int=size_of(level)
    var walls:Dictionary=wall_map(level)
    for p in walls:
        var actual:int=0
        for q in neighbors(int(p),n):
            if int(entries[q])==1:actual+=1
        if actual>int(walls[p]):return str(TranslationServer.translate("A numbered wall has more bulbs than allowed."))
    # Neutral: nothing to report. The progress line already counts the lit squares, and the rules stay in the headline paragraph.
    return ""

## Lit open squares and total open squares, as [lit, open]. Walls are not counted.
static func lit_count(level:Dictionary,entries:Array)->Array:
    var n:int=size_of(level)
    var walls:Dictionary=wall_map(level)
    var lit:int=0
    var open:int=0
    for p in range(n*n):
        if walls.has(p):continue
        open+=1
        if illuminated(level,entries,p):lit+=1
    return [lit,open]

static func _sees_any_lamp(p:int,placed:Array,walls:Dictionary,n:int)->bool:
    for lamp in placed:
        if visible(p,int(lamp),walls,n):return true
    return false

## One forced deduction from the current state, or {} when neither rule applies.
## Never places a lamp. Rule A: a numbered wall still needing exactly as many lamps
## as it has open neighbours that can take one; the target must hold a lamp.
## Rule B: a numbered wall already at its count; its open neighbours must stay dark.
## Cross notes are ignored, so the hint stays sound whatever notes the player made.
static func hint(level:Dictionary,entries:Array)->Dictionary:
    if not valid_entries(level,entries) or not no_collision(level,entries):return {}
    if complete(level,entries):return {}
    var n:int=size_of(level)
    var walls:Dictionary=wall_map(level)
    for w in walls:
        var lamps_here:int=0
        for q in neighbors(int(w),n):
            if int(entries[q])==1:lamps_here+=1
        if lamps_here>int(walls[w]):return {}
    var placed:Array=lamps(entries)
    var wall_ids:Array=walls.keys()
    wall_ids.sort()
    var found:Dictionary={}
    for w in wall_ids:
        var need:int=int(walls[w])
        var have:int=0
        var candidates:Array=[]
        for q in neighbors(int(w),n):
            if walls.has(q):continue
            if int(entries[q])==1:have+=1
            elif not _sees_any_lamp(q,placed,walls,n):candidates.append(q)
        var remaining:int=need-have
        if remaining>0 and candidates.size()==remaining:
            var target:int=int(candidates[0])
            for q in candidates:
                if int(entries[q])==0:
                    target=int(q)
                    break
            found={"cell":target,"kind":"lamp","wall":int(w),
                "text":TranslationServer.translate("Look at the wall marked %d in row %d, column %d: it still needs %d lamp(s), and only %d open square(s) beside it can take one. The highlighted square needs a lamp.")%[need,int(int(w)/n)+1,int(w)%n+1,remaining,candidates.size()]}
            break
    if found.is_empty():
        for w in wall_ids:
            var need_dark:int=int(walls[w])
            var have_dark:int=0
            var open_dark:Array=[]
            for q in neighbors(int(w),n):
                if walls.has(q):continue
                if int(entries[q])==1:have_dark+=1
                elif not _sees_any_lamp(q,placed,walls,n):open_dark.append(q)
            if have_dark!=need_dark:continue
            for q in open_dark:
                if int(entries[q])==0:
                    found={"cell":int(q),"kind":"dark","wall":int(w),
                        "text":TranslationServer.translate("Look at the wall marked %d in row %d, column %d: it already has its %d lamp(s), so the highlighted square stays dark.")%[need_dark,int(int(w)/n)+1,int(w)%n+1,need_dark]}
                    break
            if not found.is_empty():break
    return found

## Exhaustive backtracking solver. Every open cell is decided lamp or not-lamp
## in row-major order. Branches are pruned only when no solution can exist:
## a lamp that sees another lamp, a wall over its count, a wall that can no
## longer reach its count, or a white cell whose every possible light is decided and dark.
static func count_solutions(level:Dictionary,limit:int=2)->int:
    if not valid_level(level):return 0
    var n:int=size_of(level)
    var walls:Dictionary=wall_map(level)
    var ctx:Dictionary={"walls":walls,"limit":limit,"found":0,"open":[],"idx":{},
        "vis":{},"cand":{},"cw":{},"rem":{},"cnt":{},"by_step":[],"lamp":[],"m":0}
    for p in range(n*n):
        if not walls.has(p):
            ctx["idx"][p]=ctx["open"].size()
            ctx["open"].append(p)
    var m:int=ctx["open"].size()
    ctx["m"]=m
    ctx["lamp"].resize(m)
    ctx["lamp"].fill(false)
    for i in range(m):ctx["by_step"].append([])
    for w in walls:
        var free:int=0
        for q in neighbors(int(w),n):
            if not walls.has(q):free+=1
        if free==0 and int(walls[w])>0:return 0
        ctx["rem"][w]=free
        ctx["cnt"][w]=0
    for p in ctx["open"]:
        var vis_list:Array=[]
        for q in ctx["open"]:
            if q!=p and visible(p,q,walls,n):vis_list.append(q)
        ctx["vis"][p]=vis_list
        var cand_list:Array=[p]+vis_list
        ctx["cand"][p]=cand_list
        var last:int=0
        for q in cand_list:last=maxi(last,int(ctx["idx"][q]))
        ctx["by_step"][last].append(p)
        var adj_walls:Array=[]
        for q in neighbors(p,n):
            if walls.has(q):adj_walls.append(q)
        ctx["cw"][p]=adj_walls
    _solve_step(0,ctx)
    return int(ctx["found"])

static func _solve_step(i:int,ctx:Dictionary)->bool:
    if i==int(ctx["m"]):
        ctx["found"]=int(ctx["found"])+1
        return int(ctx["found"])>=int(ctx["limit"])
    var p:int=int(ctx["open"][i])
    var lamp:Array=ctx["lamp"]
    var idx:Dictionary=ctx["idx"]
    var walls:Dictionary=ctx["walls"]
    var cw:Array=ctx["cw"][p]
    for take in [true,false]:
        if take:
            var blocked:bool=false
            for q in ctx["vis"][p]:
                if lamp[int(idx[q])]:
                    blocked=true
                    break
            if not blocked:
                for w in cw:
                    if int(ctx["cnt"][w])+1>int(walls[w]):
                        blocked=true
                        break
            if blocked:continue
        lamp[i]=take
        for w in cw:
            ctx["rem"][w]=int(ctx["rem"][w])-1
            if take:ctx["cnt"][w]=int(ctx["cnt"][w])+1
        var ok:bool=true
        for w in cw:
            if int(ctx["cnt"][w])+int(ctx["rem"][w])<int(walls[w]):ok=false
        if ok:
            for q in ctx["by_step"][i]:
                var lit:bool=false
                for x in ctx["cand"][q]:
                    if lamp[int(idx[x])]:
                        lit=true
                        break
                if not lit:
                    ok=false
                    break
        var stop:bool=_solve_step(i+1,ctx) if ok else false
        for w in cw:
            ctx["rem"][w]=int(ctx["rem"][w])+1
            if take:ctx["cnt"][w]=int(ctx["cnt"][w])-1
        lamp[i]=false
        if stop:return true
    return false
