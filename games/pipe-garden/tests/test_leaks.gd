extends SceneTree
## Pipe Garden leaks and route order: a solved board has no leaking ports and a single
## water route from one end to the other; a blank board leaks; bad input returns empty.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const PipeTile=preload("res://scripts/pipe_tile.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(180.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("leaks test watchdog")
    quit(1)

func _run()->void:
    for i in range(Factory.COUNT):
        var level:Dictionary=Factory.make(i)
        var n:int=Rules.side(level)
        var total:int=n*n
        var solution:Array=Factory.reference_solution(i)
        var blank:Array=Rules.blank(level)

        # Solved board: no leaks.
        expect(Rules.leaks(level,solution).is_empty(),"board %d: solved board has no leaks"%(i+1))

        # Solved board: route covers every tile once, end to end, along neighbours.
        var route:Array=Rules.route_order(level,solution)
        expect(route.size()==total,"board %d: route visits every tile"%(i+1))
        var distinct:Dictionary={}
        for cell in route:
            distinct[int(cell)]=true
        expect(distinct.size()==total,"board %d: route tiles are distinct"%(i+1))
        var ends:Array=[]
        for k in range(total):
            if str(level["types"][k])=="E":
                ends.append(k)
        expect(ends.size()==2,"board %d: two end pieces"%(i+1))
        if route.size()>0 and ends.size()==2:
            expect(int(route[0])==int(ends[0]) and int(route[route.size()-1])==int(ends[1]),
                "board %d: route runs from first E to second E"%(i+1))
        var adjacent:bool=true
        for k in range(route.size()-1):
            var a:int=int(route[k])
            var b:int=int(route[k+1])
            var linked:bool=false
            for d in range(4):
                if Rules.neighbor(a,d,n)==b:
                    linked=true
            if not linked:
                adjacent=false
        expect(adjacent,"board %d: consecutive route tiles are neighbours"%(i+1))

        # Blank board: not complete, so no route.
        expect(not Rules.complete(level,blank),"board %d: blank board is not complete"%(i+1))
        expect(Rules.route_order(level,blank).is_empty(),"board %d: blank board has no route"%(i+1))

        # Blank board: leaks exist, but fewer than the total number of ports.
        var blank_leaks:Array=Rules.leaks(level,blank)
        var total_ports:int=0
        for p in range(total):
            total_ports+=Rules.ports(str(level["types"][p]),int(blank[p])).size()
        expect(blank_leaks.size()>0,"board %d: blank board leaks somewhere"%(i+1))
        expect(blank_leaks.size()<total_ports,"board %d: leaks are fewer than all ports"%(i+1))

        # leak_dirs: one entry per tile, total size matches leaks().
        var dirs:Array=Rules.leak_dirs(level,blank)
        expect(dirs.size()==total,"board %d: leak_dirs has one entry per tile"%(i+1))
        var dir_total:int=0
        for entry in dirs:
            dir_total+=entry.size()
        expect(dir_total==blank_leaks.size(),"board %d: leak_dirs total matches leaks()"%(i+1))

        # Invalid entries (one value short): no leaks, no route.
        var short:Array=solution.duplicate()
        short.pop_back()
        expect(Rules.leaks(level,short).is_empty(),"board %d: short entries give no leaks"%(i+1))
        expect(Rules.route_order(level,short).is_empty(),"board %d: short entries give no route"%(i+1))

    # Hand-made: board 0 cell 0 is an end piece; orientation 1 points up, off the board.
    var board0:Dictionary=Factory.make(0)
    var pointing_up:Array=Rules.blank(board0)
    pointing_up[0]=1
    expect(Rules.valid_entries(board0,pointing_up),"hand-made entries are valid")
    expect(Rules.leaks(board0,pointing_up).has([0,Rules.U]),"end piece pointing off the top edge leaks up")
    expect(Rules.leak_dirs(board0,pointing_up)[0].has(Rules.U),"leak_dirs reports the upward leak on cell 0")

    # Pipe tile: stores and draws the leaks without touching its piece state.
    var tile=PipeTile.new()
    tile.set_piece("E",1,false)
    tile.set_leaks([0])
    expect(tile.leaks==[0],"pipe tile stores its leaking directions")
    expect(tile.kind=="E" and tile.orientation==1,"set_leaks leaves the piece unchanged")
    tile.free()

    print("leaks checks=%d failures=%d"%[checks,failures])
    quit(1 if failures>0 else 0)
