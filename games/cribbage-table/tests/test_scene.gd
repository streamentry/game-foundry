extends SceneTree
const R=preload("res://scripts/rules.gd")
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
    scene.restart()
    for _round in range(4):
        if scene.phase=="finished":
            break
        check(scene.hands[0].size()==6,"six dealt")
        scene.pick(scene.hands[0][0])
        scene.pick(scene.hands[0][1])
        scene.discard()
        for _step in range(16):
            if scene.phase!="peg":
                break
            var cards=R.legal(scene.hands[0],scene.total)
            if scene.turn!=0 or cards.is_empty():
                check(false,"stalled pegging")
                break
            scene.human_play(cards[0])
        check(scene.phase=="counted" or scene.phase=="finished","round completes")
        if scene.phase=="counted":
            scene.deal()
    check(scene.read_data().get("scores",[]).size()==2,"save readback")
    scene.queue_free()
    await process_frame
    print("SCENE_FAILURES: ",failures)
    quit(0 if failures==0 else 1)
