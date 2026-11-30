extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
var scores=[0,0]
var dealer=0
var hands=[[],[]]
var kept=[[],[]]
var crib: Array=[]
var starter=-1
var stock: Array=[]
var selected: Array=[]
var seq: Array=[]
var total=0
var turn=0
var last=-1
var passed=[false,false]
var phase="discard"
var note=""
var round_end=false
func _ready() -> void:
    setup()
    var s=read_data()
    var v=s.get("scores")
    if v is Array and v.size()==2 and s.get("dealer") in [0,1]:
        if (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float) and v[0]>=0 and v[1]>=0 and v[0]<=121 and v[1]<=121:
            scores=[int(v[0]),int(v[1])]
            dealer=int(s["dealer"])
    deal()
func persist() -> void:
    save_data({"scores":scores,"dealer":dealer})
func award(p: int,n: int) -> void:
    scores[p]=mini(121,scores[p]+n)
    if scores[p]>=121:
        phase="finished"
        note+=" Player %d wins!" % (p+1)
func restart() -> void:
    scores=[0,0]
    dealer=0
    persist()
    deal()
func deal() -> void:
    if scores[0]>=121 or scores[1]>=121:
        phase="finished"
        note="Match complete."
        render()
        return
    stock=R.deck()
    stock.shuffle()
    hands=[[],[]]
    kept=[[],[]]
    crib.clear()
    selected.clear()
    seq.clear()
    total=0
    starter=-1
    last=-1
    passed=[false,false]
    round_end=false
    phase="discard"
    for i in range(6):
        hands[0].append(stock.pop_back())
        hands[1].append(stock.pop_back())
    turn=1-dealer
    note="Choose two cards for the %s crib." % ("your" if dealer==0 else "computer's")
    render()
func pick(c: int) -> void:
    if phase!="discard":
        return
    if c in selected:
        selected.erase(c)
    elif selected.size()<2:
        selected.append(c)
    render()
func discard() -> void:
    if phase!="discard" or selected.size()!=2:
        return
    for c in selected:
        hands[0].erase(c)
        crib.append(c)
    for c in R.cpu_discards(hands[1]):
        hands[1].erase(c)
        crib.append(c)
    kept=hands.duplicate(true)
    starter=stock.pop_back()
    phase="peg"
    note="Starter: "+R.name_card(starter)+". Non-dealer leads."
    if R.rank(starter)==11:
        award(dealer,2)
        note+=" Heels: dealer +2."
    if phase!="finished":
        advance()
    else:
        persist()
    render()
func reset_count() -> void:
    var lead=1-last if last>=0 else turn
    seq.clear()
    total=0
    passed=[false,false]
    last=-1
    turn=lead if not hands[lead].is_empty() else 1-lead
func play_card(p: int,c: int) -> void:
    if phase!="peg" or p!=turn or not c in R.legal(hands[p],total):
        return
    var pts=R.peg_points(seq,c,total)
    hands[p].erase(c)
    total+=R.value(c)
    seq.append(c)
    last=p
    note="Player %d played %s · count %d · +%d" % [p+1,R.name_card(c),total,pts]
    award(p,pts)
    if phase=="finished":
        persist()
        return
    turn=1-p
    if total==31:
        reset_count()
    elif hands[0].is_empty() and hands[1].is_empty():
        note+=" Last card +1."
        award(p,1)
        if phase=="finished":
            persist()
            return
        reset_count()
func advance() -> void:
    # Run only forced passes and CPU moves; stop at a player decision.
    for step in range(40):
        if phase!="peg":
            return
        if hands[0].is_empty() and hands[1].is_empty():
            count_round()
            return
        var legal=R.legal(hands[turn],total)
        if passed[turn] or legal.is_empty():
            passed[turn]=true
            if passed[1-turn]:
                if last>=0:
                    note+=" Go: player %d +1." % (last+1)
                    award(last,1)
                    if phase=="finished":
                        persist()
                        return
                reset_count()
            else:
                turn=1-turn
            continue
        if turn==0:
            return
        play_card(1,R.cpu_play(hands[1],seq,total))
func human_play(c: int) -> void:
    play_card(0,c)
    advance()
    render()
func count_round() -> void:
    if phase!="peg":
        return
    var first=1-dealer
    var a=R.hand_points(kept[first],starter)
    var b=R.hand_points(kept[dealer],starter)
    var d=R.hand_points(crib,starter,true)
    phase="counted"
    note="Non-dealer hand +%d; dealer hand +%d; crib +%d." % [a["total"],b["total"],d["total"]]
    award(first,a["total"])
    if phase!="finished":
        award(dealer,b["total"])
    if phase!="finished":
        award(dealer,d["total"])
    round_end=true
    if phase!="finished":
        dealer=1-dealer
    persist()
func cards_line(cards: Array) -> String:
    var a: Array[String]=[]
    for c in cards:
        a.append(R.name_card(c))
    return "  ".join(a)
func render() -> void:
    clear()
    header("Cribbage Table","Race to 121 · two-player practice",render)
    label(page,"You %d     Computer %d" % scores,26)
    label(page,note,19)
    if phase=="discard":
        label(page,"Choose two for the crib.")
        var g=grid(page,3)
        for c in hands[0]:
            btn(g,R.name_card(c)+(" ✓" if c in selected else ""),func(): pick(c),true,c in selected,23)
        btn(page,"Discard & begin",discard,selected.size()==2)
    elif phase=="peg":
        label(page,"Starter "+R.name_card(starter)+" · Count "+str(total),24)
        label(page,"Sequence: "+cards_line(seq),18)
        var g=grid(page,3)
        for c in hands[0]:
            btn(g,R.name_card(c),func(): human_play(c),turn==0 and c in R.legal(hands[0],total),false,23)
    elif phase=="counted":
        label(page,"Your hand: "+cards_line(kept[0]),18)
        label(page,"Computer hand: "+cards_line(kept[1]),18)
        label(page,"Crib: "+cards_line(crib),18)
        btn(page,"Next deal",deal)
    else:
        btn(page,"New match",restart)
    if phase!="finished":
        btn(page,"Restart match",restart)
    label(page,"C clubs · D diamonds · H hearts · S spades. Peg 15/31, pairs, runs and last card. No card may take the count above 31.",16)
