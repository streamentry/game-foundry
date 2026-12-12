extends SceneTree
## Independent route oracle: brute-force every chain of exactly `moves`
## unused shown cards from start that ends on goal, using its own one-letter
## check. Each board must have exactly one such route, equal to the reference,
## and Rules.count_solutions must agree.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func oracle_one_letter(a:String,b:String)->bool:
    if a.length()!=4 or b.length()!=4:return false
    var diff:int=0
    for i in range(4):
        if a[i]!=b[i]:diff+=1
    return diff==1

func oracle_search(words:Array,start:String,current:String,goal:String,steps_left:int,used:Array,route:Array,routes:Array,stats:Dictionary)->void:
    stats["states"]=int(stats["states"])+1
    if routes.size()>=3:return
    if steps_left==0:
        if current==goal:routes.append(route.duplicate())
        return
    for i in range(words.size()):
        if used[i]:continue
        var word:String=str(words[i])
        if word==start:continue
        if not oracle_one_letter(current,word):continue
        used[i]=true
        route.append(i+1)
        oracle_search(words,start,word,goal,steps_left-1,used,route,routes,stats)
        route.pop_back()
        used[i]=false
        if routes.size()>=3:return

func _initialize()->void:
    var min_states:int=2147483647
    var max_states:int=-1
    var max_board:int=-1
    for index in range(Factory.COUNT):
        var board:Dictionary=Factory.make(index)
        var words:Array=board["words"]
        var start:String=str(board["start"])
        var goal:String=str(board["goal"])
        var used:Array=[]
        used.resize(words.size())
        used.fill(false)
        var routes:Array=[]
        var stats:Dictionary={"states":0}
        oracle_search(words,start,start,goal,int(board["moves"]),used,[],routes,stats)
        var states:int=int(stats["states"])
        if states<min_states:min_states=states
        if states>max_states:
            max_states=states
            max_board=index
        var label:String=str(index+1)
        expect(routes.size()==1,"board %s has exactly one oracle route (found %d)"%[label,routes.size()])
        if routes.size()==1:
            var reference:Array=Factory.reference_solution(index)
            var route:Array=[]
            for v in routes[0]:
                route.append(int(v))
            expect(route==reference,"board %s oracle route %s matches reference %s"%[label,str(route),str(reference)])
        expect(Rules.count_solutions(board,2)==1,"board %s Rules.count_solutions(limit 2) is 1"%label)
    print("Oracle: states min=%d max=%d (board %d)" % [min_states,max_states,max_board+1])
    print("Route oracle: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
