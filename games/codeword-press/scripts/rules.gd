extends RefCounted
const LEVELS = [{"codes":[1,0,5,0,7,9,0,3,0,23,4,1,1,9,5,7,0,7,0,4,5,0,11,0,7],"bank":["APPLE","EMPTY","PLATE","TREAT"],"givens":[4,5],"answer":["","P","","M","A","E","","T","","L","","Y","","","","","","","","","","","","R","","",""]},{"codes":[15,0,15,0,3,23,0,7,0,7,21,10,5,23,15,12,0,8,0,12,11,0,6,0,11],"bank":["AMBER","REACH","ROBIN","TORCH"],"givens":[21,15],"answer":["","","","T","","B","N","O","I","","M","H","C","","","R","","","","","","A","","E","","",""]},{"codes":[15,0,13,0,7,16,0,5,0,13,21,1,25,19,11,8,0,11,0,11,20,0,8,0,19],"bank":["ANGLE","BOARD","STEEL","TIGER"],"givens":[21,11],"answer":["","N","","","","I","","S","R","","","E","","T","","B","O","","","L","D","A","","","","G",""]},{"codes":[25,0,20,0,3,11,0,2,0,25,8,7,9,25,22,2,0,25,0,16,13,0,19,0,25],"bank":["BAKER","ELBOW","TOKEN","VERSE"],"givens":[8,22],"answer":["","","O","V","","","","A","B","K","","L","","W","","","S","","","N","T","","R","","","E",""]},{"codes":[17,0,17,0,9,11,0,16,0,16,1,18,9,9,7,12,0,3,0,11,18,0,23,0,12],"bank":["BERRY","ROYAL","TABLE","TORCH"],"givens":[1,7],"answer":["","B","","C","","","","Y","","R","","A","L","","","","O","T","E","","","","","H","","",""]},{"codes":[23,0,15,0,17,21,0,13,0,21,17,10,21,9,19,10,0,3,0,8,8,0,8,0,5],"bank":["BAKER","BLACK","SHAPE","TABLE"],"givens":[17,19],"answer":["","","","P","","R","","","E","C","L","","","H","","S","","B","","K","","A","","T","","",""]},{"codes":[5,0,9,0,7,8,0,7,0,3,20,7,11,11,8,3,0,25,0,11,13,0,3,0,18],"bank":["AMBER","BLOOM","GLOVE","LEMON"],"givens":[20,8],"answer":["","","","E","","A","","L","M","G","","O","","R","","","","","N","","B","","","","","V",""]},{"codes":[11,0,25,0,23,16,0,19,0,2,12,6,11,9,4,13,0,9,0,13,9,0,21,0,6],"bank":["AMBER","BOARD","SCARF","VIDEO"],"givens":[12,4],"answer":["","","I","","D","","O","","","R","","A","B","E","","","M","","","C","","F","","V","","S",""]},{"codes":[1,0,15,0,12,6,0,11,0,1,12,11,17,3,21,5,0,26,0,5,11,0,5,0,11],"bank":["AMBER","BAKER","BRICK","PRIZE"],"givens":[12,21],"answer":["","A","","C","","E","M","","","","","R","B","","","P","","I","","","","K","","","","","Z"]},{"codes":[13,0,9,0,4,5,0,12,0,20,1,13,23,3,15,20,0,17,0,23,10,0,23,0,5],"bank":["BREAD","ROBIN","THEME","VIDEO"],"givens":[1,15],"answer":["","B","","A","V","O","","","","T","N","","H","R","","D","","M","","","I","","","E","","",""]},{"codes":[23,0,21,0,1,5,0,22,0,6,26,6,12,5,3,11,0,6,0,13,15,0,19,0,6],"bank":["CEDAR","VERSE","WIDEN","YACHT"],"givens":[26,3],"answer":["","V","","R","","A","E","","","","","H","D","S","","T","","","","N","","W","I","Y","","","C"]},{"codes":[7,0,25,0,1,9,0,3,0,3,25,8,9,5,20,8,0,12,0,11,11,0,11,0,8],"bank":["CHAIR","COAST","NORTH","YACHT"],"givens":[25,20],"answer":["","N","","O","","I","","Y","H","A","","T","S","","","","","","","","R","","","","","C",""]},{"codes":[1,0,3,0,4,21,0,7,0,17,13,26,21,7,25,26,0,22,0,20,23,0,22,0,11],"bank":["CHARM","GRASS","LEMON","YACHT"],"givens":[13,25],"answer":["","Y","","G","L","","","R","","","","N","","C","","","","E","","","O","A","S","T","","M","H"]},{"codes":[15,0,8,0,1,25,0,9,0,17,11,13,17,3,22,13,0,17,0,25,22,0,23,0,16],"bank":["CHEST","GREEN","METAL","YACHT"],"givens":[11,22],"answer":["","M","","S","","","","","G","R","","C","","H","","Y","L","E","","","","","T","N","","A",""]},{"codes":[13,0,11,0,1,17,0,7,0,10,1,6,23,25,26,5,0,21,0,17,3,0,13,0,21],"bank":["CEDAR","CLOUD","IVORY","YACHT"],"givens":[1,26],"answer":["","C","","T","","H","L","V","","","E","I","","Y","","","","A","","","","R","","O","","U","D"]},{"codes":[3,0,21,0,1,5,0,16,0,16,7,19,5,23,17,21,0,11,0,5,17,0,17,0,26],"bank":["COAST","HEART","METAL","YACHT"],"givens":[7,17],"answer":["","M","","Y","","A","","C","","","","R","","","","","E","T","","O","","H","","S","","","L"]}]
const SLOTS = [[10,11,12,13,14],[0,5,10,15,20],[2,7,12,17,22],[4,9,14,19,24]]
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
static func blank(p: Dictionary) -> Array:
    var a: Array = []
    a.resize(27)
    a.fill("")
    for n in p["givens"]:
        a[n] = p["answer"][n]
    return a
static func valid(p: Dictionary,a: Array) -> bool:
    if a.size()!=27 or a[0]!="":
        return false
    var seen: Array = []
    for i in range(1,27):
        var v=a[i]
        if not v is String or v.length()>1:
            return false
        if v!="":
            if not v in LETTERS or v in seen or not i in p["codes"]:
                return false
            seen.append(v)
        if i in p["givens"] and v!=p["answer"][i]:
            return false
    return true
static func assign(p: Dictionary,a: Array,n: int,c: String) -> Array:
    if n<=0 or n>26 or n in p["givens"] or not n in p["codes"] or c.length()>1 or (c!="" and not c in LETTERS):
        return a
    var next=a.duplicate()
    if c!="":
        var other=next.find(c)
        if other in p["givens"]:
            return a
        if other>=0:
            next[other]=""
    next[n]=c
    return next
static func complete(p: Dictionary,a: Array) -> bool:
    if not valid(p,a):
        return false
    var words: Array = []
    for slot in SLOTS:
        var w=""
        for pos in slot:
            w+=a[p["codes"][pos]]
        if not w in p["bank"] or w in words:
            return false
        words.append(w)
    return words.size()==p["bank"].size()
static func solve_count(p: Dictionary, partial: Array = []) -> int:
    if partial.size()==4:
        var a=blank(p)
        for k in range(4):
            var w: String=p["bank"][partial[k]]
            for j in range(5):
                var n=p["codes"][SLOTS[k][j]]
                if a[n]!="" and a[n]!=w[j]:
                    return 0
                a[n]=w[j]
        return 1 if complete(p,a) else 0
    var total=0
    for i in range(4):
        if not i in partial:
            total+=solve_count(p,partial+[i])
    return total
