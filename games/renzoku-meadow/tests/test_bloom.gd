extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Bloom=preload("res://scripts/bloom.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(18.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Bloom test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

## Overlay-local rectangle of a tile.
func _tile_rect(app,index:int)->Rect2:
    var origin:Vector2=app.overlay.get_global_rect().position
    var cell:Control=app.cells[index]
    return Rect2(cell.get_global_rect().position-origin,cell.size)

## Expected bar centre for a dotted edge, computed independently of main.gd.
func _expected_centre(app,a:int,b:int)->Vector2:
    var ra:Rect2=_tile_rect(app,a)
    var rb:Rect2=_tile_rect(app,b)
    if b==a+1:
        return Vector2((ra.end.x+rb.position.x)*0.5,ra.get_center().y)
    return Vector2(ra.get_center().x,(ra.end.y+rb.position.y)*0.5)

func _has_centre(centres:Array,target:Vector2)->bool:
    for c in centres:
        if (c as Vector2).distance_to(target)<0.001:return true
    return false

func _run()->void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame

    # a. Geometry of the flower itself.
    var centre:Vector2=Vector2(10.0,20.0)
    var petals:Array=Bloom.petals(centre)
    expect(petals.size()==5,"bloom has five petals")
    var all_on_radius:bool=true
    for p in petals:
        if absf((p as Vector2).distance_to(centre)-Bloom.RADIUS)>=0.001:all_on_radius=false
    expect(all_on_radius,"every petal centre sits at RADIUS from the flower centre")
    var first:Vector2=petals[0]
    expect(absf(first.x-centre.x)<0.001 and first.y<centre.y,"first petal points straight up")
    var steps_equal:bool=true
    for k in range(petals.size()):
        var a0:float=((petals[k] as Vector2)-centre).angle()
        var a1:float=((petals[(k+1)%petals.size()] as Vector2)-centre).angle()
        if absf(fposmod(a1-a0,TAU)-TAU/5.0)>=0.001:steps_equal=false
    expect(steps_equal,"petals are spaced 72 degrees apart")
    expect(Bloom.fits_gap(Vector2(82.0,38.0),Rect2(0,0,76,76),Rect2(88,0,76,76)),
        "a flower in the middle of a 12 px gap fits")
    expect(not Bloom.fits_gap(Vector2(80.0,38.0),Rect2(0,0,76,76),Rect2(88,0,76,76)),
        "a flower that reaches into a tile is rejected")

    # b. Unsolved board has no blooms.
    expect(app.bloom_centers().is_empty(),"unsolved board draws no blooms")

    # c. Solve through the player path.
    var answer:Array=Factory.reference_solution(0)
    var before:Array=app.state["entries"].duplicate()
    for i in range(answer.size()):
        if int(before[i])==0:
            app._select(i)
            app._enter(int(answer[i]))
    await process_frame
    await process_frame
    expect(Rules.complete(app.level,app.state["entries"]),"board 0 solved through player controls")
    var centres:Array=app.bloom_centers()
    var dotted:Array=app.level["dots"]
    expect(centres.size()==dotted.size(),"one bloom per dotted edge")
    var all_fit:bool=true
    var all_listed:bool=true
    for pair in dotted:
        var a:int=int(pair[0])
        var b:int=int(pair[1])
        var expected:Vector2=_expected_centre(app,a,b)
        if not _has_centre(centres,expected):all_listed=false
        if not Bloom.fits_gap(expected,_tile_rect(app,a),_tile_rect(app,b)):all_fit=false
    expect(all_listed,"each dotted edge has its bloom at the bar centre")
    expect(all_fit,"every bloom fits its gap without covering a tile")

    # d. Reduce motion does not change the static drawing.
    var reduced_before:bool=app.motion.reduced_motion
    var normal:Array=app.bloom_centers()
    app.motion.reduced_motion=true
    app._refresh()
    await process_frame
    var reduced:Array=app.bloom_centers()
    expect(reduced.size()==normal.size(),"reduce motion keeps the same number of blooms")
    var same:bool=true
    for i in range(normal.size()):
        if (normal[i] as Vector2).distance_to(reduced[i] as Vector2)>=0.001:same=false
    expect(same,"reduce motion keeps the same bloom positions")
    app.motion.reduced_motion=reduced_before

    # e. Undo removes the solve and its blooms.
    app._undo()
    await process_frame
    expect(not Rules.complete(app.level,app.state["entries"]),"undo leaves the board unsolved")
    expect(app.bloom_centers().is_empty(),"undo removes the blooms")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Bloom: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
