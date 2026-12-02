extends SceneTree
const Main=preload("res://scripts/main.gd")
const R=preload("res://scripts/rules.gd")
var failures=0
func check(ok: bool,what: String) -> void:
    if not ok:
        failures+=1
        push_error(what)
func _initialize() -> void:
    call_deferred("run")
func _spawn():
    var s=load("res://scenes/main.tscn").instantiate()
    root.add_child(s)
    await process_frame
    return s
# Plays human cards until two have been played and the turn is stable (play or decision).
func _drive_two_turns(s) -> void:
    var plays=0
    for _g in range(300):
        if s.phase=="play" and not s.hands[0].is_empty():
            s.human_card(s.hands[0][0])
            plays+=1
        elif s.phase=="match":
            s.choose_match(R.matches(s.pending,s.table)[0])
        elif s.phase=="decision":
            s.koi_koi()
        else:
            break
        if plays>=2 and (s.phase=="play" or s.phase=="decision"):
            break
func run() -> void:
    # CI isolates XDG_DATA_HOME. This test writes a local playtest save.
    # a) a live round survives quit and reload
    var s1=await _spawn()
    s1.qa_reset(7)
    _drive_two_turns(s1)
    check(s1.phase=="play" or s1.phase=="decision","reached a stable turn")
    check(s1.read_data().has("live"),"stable turn writes a live round")
    var want_hands: Array=s1.hands.duplicate(true)
    var want_table: Array=s1.table.duplicate(true)
    var want_deck: Array=s1.deck.duplicate(true)
    var want_captured: Array=s1.captured.duplicate(true)
    var want_previous: int=s1.previous
    var want_phase: String=s1.phase
    s1.queue_free()
    await process_frame
    var s2=await _spawn()
    check(s2.hands==want_hands,"resume restores hands")
    check(s2.table==want_table,"resume restores table")
    check(s2.deck==want_deck,"resume restores deck")
    check(s2.captured==want_captured,"resume restores captured")
    check(s2.previous==want_previous,"resume restores previous")
    check(s2.phase==want_phase,"resume restores phase")
    # b) strict validation of the saved live round
    var live: Dictionary=s2.read_data().get("live",{})
    check(Main.valid_live(live),"saved live round is valid")
    var bad: Dictionary=live.duplicate(true)
    bad["deck"][0]=bad["table"][0]
    check(not Main.valid_live(bad),"duplicated card rejected")
    bad=live.duplicate(true)
    bad["deck"][0]=48
    check(not Main.valid_live(bad),"card id 48 rejected")
    bad=live.duplicate(true)
    bad["deck"][0]="3"
    check(not Main.valid_live(bad),"string card rejected")
    bad=live.duplicate(true)
    bad["phase"]="match"
    check(not Main.valid_live(bad),"match phase rejected")
    bad=live.duplicate(true)
    bad["hands"]=[bad["hands"][0]]
    check(not Main.valid_live(bad),"missing hand rejected")
    check(not Main.valid_live(42),"non-dictionary rejected")
    check(not Main.valid_live("live"),"string rejected")
    # c) a finished round clears the live round
    var guard=0
    while s2.phase!="round_end" and s2.phase!="finished" and guard<200:
        guard+=1
        if s2.phase=="decision":
            s2.stop_now()
        elif s2.phase=="match":
            s2.choose_match(R.matches(s2.pending,s2.table)[0])
        elif s2.phase=="play" and not s2.hands[0].is_empty():
            s2.human_card(s2.hands[0][0])
        else:
            break
    check(s2.phase=="round_end","round completes")
    check(not s2.read_data().has("live"),"round end clears live round")
    check(s2.read_data().get("round",0)==1,"round end advances the saved round")
    s2.queue_free()
    await process_frame
    # d) a legacy save without a live round deals a fresh round
    var s3=await _spawn()
    s3.save_data({"scores":[3,1],"round":2,"coach":2,"reduced_motion":false})
    s3.queue_free()
    await process_frame
    var s4=await _spawn()
    check(s4.scores==[3,1],"legacy scores load")
    check(s4.round_index==2,"legacy round loads")
    check(s4.phase=="play","legacy save deals a play phase")
    check(s4.hands[0].size()==8,"legacy save deals a fresh hand")
    # e) a corrupted live round falls back to a fresh deal
    var base: Dictionary=s4.read_data().get("live",{}).duplicate(true)
    check(not base.is_empty(),"fresh deal writes a live round")
    base["deck"][0]=base["table"][0]
    check(not Main.valid_live(base),"corrupted live round rejected")
    s4.save_data({"scores":[1,2],"round":1,"coach":2,"reduced_motion":false,"live":base})
    s4.queue_free()
    await process_frame
    var s5=await _spawn()
    check(s5.hands[0].size()==8 and s5.phase=="play","corrupted live falls back to a fresh deal")
    # cleanup: leave a sane save behind
    s5.restart()
    s5.queue_free()
    await process_frame
    print("RESUME_FAILURES: %d" % failures)
    quit(0 if failures==0 else 1)
