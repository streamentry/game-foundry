extends SceneTree
const R=preload("res://scripts/rules.gd")
const Main=preload("res://scripts/main.gd")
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
# Plays one full six-round match with the same loop as test_scene.gd.
func _play_match(s) -> void:
    s.restart()
    var guard=0
    while s.phase!="finished" and guard<3000:
        guard+=1
        if s.phase=="round_end":
            s.deal()
        elif s.phase=="decision":
            s.stop_now()
        elif s.phase=="match":
            s.choose_match(R.matches(s.pending,s.table)[0])
        elif s.phase=="play" and not s.hands[0].is_empty():
            s.human_card(s.hands[0][0])
        else:
            break
func run() -> void:
    # CI isolates XDG_DATA_HOME. This test writes a local playtest save.
    # a) a legacy save without record keys loads with zero records
    var s1=await _spawn()
    s1.save_data({"scores":[0,0],"round":0,"coach":2,"reduced_motion":false})
    s1.queue_free()
    await process_frame
    var s2=await _spawn()
    check(s2.matches_played==0,"legacy matches load as 0")
    check(s2.matches_won==0,"legacy wins load as 0")
    check(s2.best_total==0,"legacy best_total loads as 0")
    check(s2.best_round==0,"legacy best_round loads as 0")
    check(s2.records_text()=="","legacy records text is empty")
    # b) a full match records one played match and the player's best numbers
    _play_match(s2)
    check(s2.phase=="finished","match finishes")
    check(s2.matches_played==1,"one match recorded")
    check(s2.matches_won==(1 if s2.scores[0]>s2.scores[1] else 0),"win count follows the match result")
    check(s2.best_total==s2.scores[0],"best total is the player's match total")
    check(s2.best_round>=0 and s2.best_round<=s2.scores[0],"best round stays within the player's total")
    check(s2.records_text()!="","records text shows after a match")
    var saved: Dictionary=s2.read_data()
    check(int(saved.get("matches",-1))==1,"matches key saved")
    check(int(saved.get("wins",-1))==s2.matches_won,"wins key saved")
    check(int(saved.get("best_total",-1))==s2.best_total,"best_total key saved")
    check(int(saved.get("best_round",-1))==s2.best_round,"best_round key saved")
    check(int(saved.get("round",-1))==6,"existing round key still saved")
    # c) reloading a finished save does not count the match again
    s2.queue_free()
    await process_frame
    var s3=await _spawn()
    check(s3.phase=="finished","finished save reloads as finished")
    check(s3.matches_played==1,"reload does not double count the match")
    check(s3.matches_won==int(saved.get("wins",0)),"reload keeps wins")
    check(s3.best_total==int(saved.get("best_total",0)),"reload keeps best total")
    check(s3.best_round==int(saved.get("best_round",0)),"reload keeps best round")
    # d) milestone copy
    check(Main.milestone_text(1)!="","milestone for the first win")
    check(Main.milestone_text(2)=="","no milestone between milestones")
    check(Main.milestone_text(5)!="","milestone for the fifth win")
    check(Main.milestone_text(50)!="","milestone for the fiftieth win")
    check(Main.milestone_text(0)=="","no milestone at zero wins")
    # e) malformed record values load as 0
    s3.save_data({"scores":[0,0],"round":0,"coach":2,"reduced_motion":false,"matches":"abc","wins":-3,"best_total":-1,"best_round":1.5})
    s3.queue_free()
    await process_frame
    var s4=await _spawn()
    check(s4.matches_played==0,"string matches loads as 0")
    check(s4.matches_won==0,"negative wins loads as 0")
    check(s4.best_total==0,"negative best_total loads as 0")
    check(s4.best_round==0,"fractional best_round loads as 0")
    # cleanup: restart keeps records, then leave a sane save behind
    s4.restart()
    check(s4.matches_played==0 and s4.records_text()=="","restart on a fresh save leaves no records")
    s4.queue_free()
    await process_frame
    print("RECORDS_FAILURES: %d" % failures)
    quit(0 if failures==0 else 1)
