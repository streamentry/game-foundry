extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
var scores=[0,0]
var round_index=0
var hands=[[],[]]
var table: Array=[]
var deck: Array=[]
var captured=[[],[]]
var previous=0
var phase="play"
var pending=-1
var from_draw=false
var note="Choose a flower card."
func _ready() -> void:
    setup()
    var s=read_data()
    var a=s.get("scores")
    var i=s.get("round",-1)
    if a is Array and a.size()==2 and (i is int or i is float) and i>=0 and i<=6:
        if (a[0] is int or a[0] is float) and (a[1] is int or a[1] is float) and a[0]>=0 and a[1]>=0 and a[0]<1000 and a[1]<1000:
            scores=[int(a[0]),int(a[1])]
            round_index=int(i)
    deal()
func persist() -> void:
    save_data({"scores":scores,"round":round_index})
func restart() -> void:
    scores=[0,0]
    round_index=0
    persist()
    deal()
func deal() -> void:
    if round_index>=6:
        phase="finished"
        note="Six rounds complete. "+("Tie." if scores[0]==scores[1] else ("You win!" if scores[0]>scores[1] else "Computer wins."))
        render()
        return
    for attempt in range(100):
        deck=R.deck()
        deck.shuffle()
        hands=[[],[]]
        captured=[[],[]]
        table=[]
        for i in range(8):
            hands[0].append(deck.pop_back())
            hands[1].append(deck.pop_back())
            table.append(deck.pop_back())
        if R.valid_deal(table):
            break
    previous=0
    phase="play"
    pending=-1
    from_draw=false
    note="Choose a card from your hand."
    render()
func finish_round(p: int,points: int,why: String) -> void:
    if p>=0:
        scores[p]+=points
    round_index+=1
    persist()
    phase="round_end"
    note=why
    render()
func human_card(c: int) -> void:
    if phase!="play" or not c in hands[0]:
        return
    hands[0].erase(c)
    from_draw=false
    human_capture(c)
func human_capture(c: int) -> void:
    var m=R.matches(c,table)
    if m.size()==2:
        phase="match"
        pending=c
        note="Choose one matching table card for "+R.card_name(c)+"."
        render()
        return
    R.capture(c,table,captured[0])
    after_capture()
func choose_match(c: int) -> void:
    if phase!="match" or not R.capture(pending,table,captured[0],c):
        return
    pending=-1
    after_capture()
func after_capture() -> void:
    if not from_draw and not deck.is_empty():
        from_draw=true
        human_capture(deck.pop_back())
        return
    var y=R.yaku(captured[0])
    if y["points"]>previous:
        if hands[0].is_empty():
            finish_round(0,y["points"],"Final hand: "+", ".join(y["sets"]))
            return
        phase="decision"
        note="Yaku: "+", ".join(y["sets"])+". Stop or continue?"
        render()
        return
    cpu_turn()
func stop_now() -> void:
    if phase!="decision":
        return
    var y=R.yaku(captured[0])
    finish_round(0,y["points"],"You scored %d: %s" % [y["points"],", ".join(y["sets"])])
func koi_koi() -> void:
    if phase!="decision":
        return
    previous=R.yaku(captured[0])["points"]
    cpu_turn()
func cpu_turn() -> void:
    if not hands[1].is_empty():
        var c=R.choose_card(hands[1],table)
        hands[1].erase(c)
        R.capture(c,table,captured[1],R.choose_match(c,table))
        if not deck.is_empty():
            var d=deck.pop_back()
            R.capture(d,table,captured[1],R.choose_match(d,table))
        var y=R.yaku(captured[1])
        if y["points"]>0:
            finish_round(1,y["points"],"Computer stopped: "+", ".join(y["sets"]))
            return
    if hands[0].is_empty() and hands[1].is_empty():
        finish_round(-1,0,"No further yaku. Round drawn.")
        return
    phase="play"
    note="Your turn. Match the same month."
    render()
func render() -> void:
    clear()
    header("Hanafuda Garden","Round %d/6 · practice koi-koi" % mini(6,round_index+1),render)
    label(page,"You %d     Computer %d" % scores,24)
    label(page,note,19)
    if phase=="finished":
        btn(page,"New match",restart)
        return
    if phase=="round_end":
        btn(page,"Continue",deal)
        btn(page,"Restart match",restart)
        return
    label(page,"Table · %d cards" % table.size(),21)
    var tg=grid(page,2)
    for c in table:
        var m=phase=="match" and c in R.matches(pending,table)
        btn(tg,R.card_name(c),func(): choose_match(c),m,m,15)
    label(page,"Your hand",21)
    var hg=grid(page,2)
    for c in hands[0]:
        btn(hg,R.card_name(c),func(): human_card(c),phase=="play",false,15)
    var y=R.yaku(captured[0])
    label(page,"Captured %d · current yaku %d" % [captured[0].size(),y["points"]],18)
    if not y["sets"].is_empty():
        label(page,", ".join(y["sets"]),17)
    if phase=="decision":
        var a=row(page)
        btn(a,"Stop +%d" % y["points"],stop_now,true,true)
        btn(a,"Koi-koi",koi_koi)
    label(page,"Match months, collect sets. Computer stops at its first yaku. No sake-view or multiplier rules in this practice variant.",16)
    btn(page,"Restart match",restart)
