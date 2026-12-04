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
    pure_checks()
    await scene_checks()
    print("Suggest failures: ",failures)
    quit(0 if failures==0 else 1)
func pure_checks() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed=4242
    for _i in 3000:
        var d: Array=R.deck()
        for k in range(47,0,-1):
            var j: int=rng.randi_range(0,k)
            var tmp=d[k]
            d[k]=d[j]
            d[j]=tmp
        var n: int=rng.randi_range(1,12)
        var hand: Array=d.slice(0,n)
        var trump: int=rng.randi_range(0,3)
        var closed: bool=rng.randi()%2==0
        var lead: int=-1
        if rng.randi()%2==0:
            lead=int(d[rng.randi_range(n,47)])
        var s: Dictionary=R.suggest(hand,lead,trump,closed)
        check(R.legal(hand,lead,trump,closed).has(s["card"]),"suggestion must be legal")
        var text: String=R.suggest_text(s["why"],"x")
        check(not text.is_empty() and text.length()<=80,"suggest text non-empty and short")
        check(R.suggest(hand,lead,trump,closed)==s,"suggest is deterministic")
    # Following: ten of hearts led; ace of hearts and trump nine of clubs both win, ace is cheapest.
    var s1: Dictionary=R.suggest([34,30,0],32,0,false)
    check(s1["card"]==34 and s1["why"]=="win","ace of hearts takes the ten: %s" % str(s1))
    # Following a nine with an open stock: play the low non-trump card (trump is diamonds here).
    var s2: Dictionary=R.suggest([34,0],24,1,false)
    check(s2["card"]==0 and s2["why"]=="throw","open stock throws the cheap card: %s" % str(s2))
func scene_checks() -> void:
    var scene=load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene.qa_reset(7)
    # Before melds are scored, a suggestion request only explains the next step.
    scene.suggest_card()
    check(scene.note=="Score your melds first, then ask for a suggestion.","suggest before melds explains the step")
    scene.score_melds()
    var before_hand: Array=scene.hands[0].duplicate()
    var before_totals: Array=scene.totals.duplicate()
    var before_lead: int=scene.lead
    scene.suggest_card()
    check(scene.hands[0]==before_hand,"suggest leaves hand unchanged")
    check(scene.totals==before_totals,"suggest leaves totals unchanged")
    check(scene.lead==before_lead,"suggest leaves lead unchanged")
    check(scene.note!="","suggest sets a note")
    scene.queue_free()
    await process_frame
