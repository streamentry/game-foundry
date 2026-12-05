extends RefCounted
## Deduction-only 4x4 Renzoku solver. It proves a board by reasoning alone:
## no guessing, no backtracking, no search. Candidates are bitmasks where
## bit n (1..4) means digit n is still possible for that cell.
const Rules=preload("res://scripts/rules.gd")

const FULL:int=30 # bits 1..4 set
const RULE_ROW_COL:String="row_col"
const RULE_EDGE:String="edge"
const RULE_HIDDEN:String="hidden_single"
const RULE_NAKED:String="naked_single"
const RULE_PAIR:String="naked_pair"
const RULE_LINE:String="line_pattern"

## Returns {"solved":bool, "grid":Array[16 ints, 0 = undetermined], "steps":int, "rules_used":Dictionary}.
static func solve(level:Dictionary)->Dictionary:
    var cand:Array=[]
    cand.resize(16)
    cand.fill(FULL)
    var placed:Array=[]
    placed.resize(16)
    placed.fill(false)
    var st:Dictionary={"cand":cand,"placed":placed,"steps":0,"dead":false,
        "rules":{RULE_ROW_COL:0,RULE_EDGE:0,RULE_HIDDEN:0,RULE_NAKED:0,RULE_PAIR:0,RULE_LINE:0},
        "edges":_edge_table(level)}
    if not _apply_givens(level,cand,placed):
        return _finish(st,level,false)
    var progress:bool=true
    while progress and not bool(st["dead"]):
        progress=false
        if _row_col(st):progress=true
        if bool(st["dead"]):break
        if _edges(st):progress=true
        if bool(st["dead"]):break
        if _hidden(st):progress=true
        if bool(st["dead"]):break
        if _naked(st):progress=true
        if bool(st["dead"]):break
        if _naked_pairs(st):progress=true
        if bool(st["dead"]):break
        # Slowest rule last: only when every simpler rule has stalled.
        if not progress and _line_patterns(st):progress=true
    return _finish(st,level,not bool(st["dead"]))

static func _edge_table(level:Dictionary)->Array:
    var out:Array=[]
    for e in Rules.edges():
        var a:int=int(e[0])
        var b:int=int(e[1])
        out.append([a,b,Rules.marked(level,a,b)])
    return out

static func _apply_givens(level:Dictionary,cand:Array,placed:Array)->bool:
    for pair in level.get("givens",[]):
        if typeof(pair)!=TYPE_ARRAY or pair.size()!=2:return false
        var cell:int=int(pair[0])
        var n:int=int(pair[1])
        if cell<0 or cell>15 or n<1 or n>4:return false
        cand[cell]=int(cand[cell])&(1<<n)
        if cand[cell]==0:return false
        placed[cell]=true
    return true

static func _count(mask:int)->int:
    var total:int=0
    for n in range(1,5):
        if mask&(1<<n):total+=1
    return total

## The single digit of a candidate mask, or 0 when the mask is not a single digit.
static func _only(mask:int)->int:
    for n in range(1,5):
        if mask==(1<<n):return n
    return 0

static func _remove(st:Dictionary,cell:int,n:int,rule:String)->bool:
    var cand:Array=st["cand"]
    if (int(cand[cell])&(1<<n))==0:return false
    cand[cell]=int(cand[cell])&~(1<<n)
    st["steps"]=int(st["steps"])+1
    st["rules"][rule]=int(st["rules"][rule])+1
    if cand[cell]==0:st["dead"]=true
    return true

static func _peers(cell:int)->Array:
    var out:Array=[]
    var row:int=cell/4
    var col:int=cell%4
    for c in range(4):
        if row*4+c!=cell:out.append(row*4+c)
    for r in range(4):
        if r*4+col!=cell:out.append(r*4+col)
    return out

static func _units()->Array:
    var out:Array=[]
    for r in range(4):
        out.append([r*4,r*4+1,r*4+2,r*4+3])
    for c in range(4):
        out.append([c,c+4,c+8,c+12])
    return out

## a. A placed digit is removed from the other cells in its row and column.
static func _row_col(st:Dictionary)->bool:
    var cand:Array=st["cand"]
    var changed:bool=false
    for cell in range(16):
        var n:int=_only(int(cand[cell]))
        if n==0:continue
        for peer in _peers(cell):
            if _remove(st,peer,n,RULE_ROW_COL):changed=true
    return changed

## b. Arc consistency on every neighbouring pair, both directions.
static func _edges(st:Dictionary)->bool:
    var cand:Array=st["cand"]
    var changed:bool=false
    for entry in st["edges"]:
        var a:int=int(entry[0])
        var b:int=int(entry[1])
        var marked:bool=bool(entry[2])
        for v in range(1,5):
            if (int(cand[a])&(1<<v))==0:continue
            if not _supported(int(cand[b]),v,marked):
                if _remove(st,a,v,RULE_EDGE):changed=true
        if bool(st["dead"]):return changed
        for w in range(1,5):
            if (int(cand[b])&(1<<w))==0:continue
            if not _supported(int(cand[a]),w,marked):
                if _remove(st,b,w,RULE_EDGE):changed=true
        if bool(st["dead"]):return changed
    return changed

static func _supported(other_mask:int,v:int,marked:bool)->bool:
    for w in range(1,5):
        if (other_mask&(1<<w))==0:continue
        if (absi(v-w)==1)==marked:return true
    return false

## c. A digit with exactly one possible cell in a row or column is placed there.
## A digit with no possible cell in a unit is a contradiction.
static func _hidden(st:Dictionary)->bool:
    var cand:Array=st["cand"]
    var placed:Array=st["placed"]
    var changed:bool=false
    for unit in _units():
        for n in range(1,5):
            var spots:Array=[]
            for cell in unit:
                if int(cand[cell])&(1<<n):spots.append(cell)
            if spots.is_empty():
                st["dead"]=true
                return changed
            if spots.size()!=1:continue
            var target:int=int(spots[0])
            if int(cand[target])==(1<<n):continue
            cand[target]=1<<n
            placed[target]=true
            st["steps"]=int(st["steps"])+1
            st["rules"][RULE_HIDDEN]=int(st["rules"][RULE_HIDDEN])+1
            changed=true
    return changed

## d. A cell with exactly one candidate is placed.
static func _naked(st:Dictionary)->bool:
    var cand:Array=st["cand"]
    var placed:Array=st["placed"]
    var changed:bool=false
    for cell in range(16):
        if placed[cell]:continue
        if _count(int(cand[cell]))!=1:continue
        placed[cell]=true
        st["steps"]=int(st["steps"])+1
        st["rules"][RULE_NAKED]=int(st["rules"][RULE_NAKED])+1
        changed=true
    return changed

## e. Naked pair: two cells of one row or column that share the same two candidates
## are the only places for those digits in that unit, so both digits leave every other cell there.
static func _naked_pairs(st:Dictionary)->bool:
    var cand:Array=st["cand"]
    var changed:bool=false
    for unit in _units():
        for i in range(4):
            for j in range(i+1,4):
                var a:int=int(unit[i])
                var b:int=int(unit[j])
                var mask:int=int(cand[a])
                if _count(mask)!=2 or int(cand[b])!=mask:continue
                for k in range(4):
                    var other:int=int(unit[k])
                    if other==a or other==b:continue
                    for n in range(1,5):
                        if (mask&(1<<n))==0:continue
                        if _remove(st,other,n,RULE_PAIR):changed=true
                if bool(st["dead"]):return changed
    return changed

## f. Line pattern: a row or column holds 1-4 once each, so it reads as one of 24 orders.
## Keep only the orders that fit every cell's candidates and the bar / no-bar rule along
## the line; a digit that appears in no surviving order at some cell is removed there.
## This is the reasoning "what can this whole row look like?"; it never guesses a digit.
static func _line_patterns(st:Dictionary)->bool:
    var cand:Array=st["cand"]
    var marks:Dictionary={}
    for entry in st["edges"]:
        marks["%d-%d"%[int(entry[0]),int(entry[1])]]=bool(entry[2])
    var changed:bool=false
    for unit in _units():
        var allowed:Array=[0,0,0,0]
        for order in _orders():
            var fits:bool=true
            for k in range(4):
                if (int(cand[int(unit[k])])&(1<<int(order[k])))==0:
                    fits=false
                    break
            if fits:
                for k in range(3):
                    var key:String="%d-%d"%[int(unit[k]),int(unit[k+1])]
                    if (absi(int(order[k])-int(order[k+1]))==1)!=bool(marks.get(key,false)):
                        fits=false
                        break
            if not fits:continue
            for k in range(4):allowed[k]=int(allowed[k])|(1<<int(order[k]))
        for k in range(4):
            var cell:int=int(unit[k])
            for n in range(1,5):
                if (int(cand[cell])&(1<<n))!=0 and (int(allowed[k])&(1<<n))==0:
                    if _remove(st,cell,n,RULE_LINE):changed=true
            if bool(st["dead"]):return changed
    return changed

## The 24 orders of 1, 2, 3, 4.
static func _orders()->Array:
    var out:Array=[]
    for a in range(1,5):
        for b in range(1,5):
            for c in range(1,5):
                for d in range(1,5):
                    if a!=b and a!=c and a!=d and b!=c and b!=d and c!=d:out.append([a,b,c,d])
    return out

static func _finish(st:Dictionary,level:Dictionary,consistent:bool)->Dictionary:
    var cand:Array=st["cand"]
    var grid:Array=[]
    grid.resize(16)
    grid.fill(0)
    var all_single:bool=true
    for cell in range(16):
        var n:int=_only(int(cand[cell]))
        if n==0:all_single=false
        grid[cell]=n
    var solved:bool=consistent and all_single and Rules.complete(level,grid)
    return {"solved":solved,"grid":grid,"steps":int(st["steps"]),"rules_used":st["rules"]}
