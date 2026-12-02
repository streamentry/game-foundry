extends SceneTree
const R=preload("res://scripts/rules.gd")
const DieFace=preload("res://scripts/kit/die_face.gd")
var failures=0
func check(ok: bool,what: String) -> void:
    if not ok:
        failures+=1
        push_error(what)
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    # CI isolates XDG_DATA_HOME. This test writes a local playtest save.
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    check(scene.page!=null and scene.page.get_child_count()>2,"scene builds controls")
    scene.restart(false)
    scene.dice=[1,5,2,3,4,6]
    scene.mask=1
    scene.keep(true)
    check(scene.scores[0]==100 and scene.turn==1,"bank and rotate")
    scene.dice=[2,2,2]
    scene.mask=7
    scene.keep(false)
    check(scene.points==200 and scene.left==6,"hot dice")
    check(scene.read_data().get("scores",[]).size()==2,"save readback")
    check(scene.read_data().get("points",0)==200,"kept points saved mid-turn")
    scene.bank_kept()
    check(scene.scores[1]==200 and scene.turn==0,"bank without forced reroll")
    scene.dice=[1,5,2,3,4,6]
    scene.left=6
    scene.mask=3
    scene.persist()
    var saved=scene.read_data()
    check(R.valid_round(saved) and saved["mask"]==3,"mid-turn roll and selection resume")
    # Presentation contract: dice are die_face instances, the Menu carries the motion switch.
    check(scene.slots.size()==6 and scene.slots[0] is DieFace,"dice are die_face instances")
    scene._open_menu(false)
    check(scene.find_children("ReduceMotionToggle","CheckButton",true,false).size()==1,"menu has Reduce motion switch")
    scene._close_sheets()
    # Farkle: the turn is lost and passes on; the points are not banked.
    scene.restart(false)
    scene.points=300
    scene._resolve_roll([2,3,4,6,2,3])
    check(scene.scores==[0,0] and scene.turn==1 and scene.points==0,"farkle loses unbanked points and passes the turn")
    check(scene.journal.back().ends_with("Farkle"),"farkle is journaled")
    check(scene.note.begins_with("Farkle") and scene.note.find("%")!=-1,"farkle note shows exact odds")
    # Advice resets on every new roll.
    scene.restart(false)
    scene.table.advice_on=true
    scene._resolve_roll([1,5,2,2,3,4])
    check(scene.table.advice_on==false,"advice resets on a new roll")
    # Records: a solo win counts for that opponent, sets the quickest win and is saved.
    scene.restart(false)
    scene.cpu=true
    scene.personality=2
    var w0: int = scene.wins[2]
    scene.scores=[scene.target-100,0]
    scene.turn=0
    scene.turns=7
    scene.dice=[1,2,3,4,6,6]
    scene.mask=1
    scene.keep(true)
    check(scene.done() and scene.wins[2]==w0+1,"solo win counts against the opponent")
    check(scene.fewest_turns>0 and scene.fewest_turns<=8,"quickest win recorded")
    check(int(scene.read_data().get("wins",[0,0,0])[2])==w0+1,"wins saved")
    # A save from before records existed still loads.
    scene.save_data({"scores":[0,0],"turn":0,"cpu":true})
    scene.wins=[0,0,0]
    scene._load()
    check(scene.wins==[0,0,0] and scene.fewest_turns>=0,"old save without records loads")
    scene.restart(false)
    # Win state: reaching the target ends the match and records it.
    scene.qa_mode("win")
    check(scene.done() and scene.scores[0]>=scene.target,"win mode reaches the target")
    check(scene.matches.size()>=1,"finished match is recorded")
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
