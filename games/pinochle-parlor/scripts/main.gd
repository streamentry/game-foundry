extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
var stock: Array=[]
var hands=[[],[]]
var melds=[0,0]
var meld_notes=["",""]
var tricks=[0,0]
var totals=[0,0]
var trump=0
var dealer=0
var leader=0
var lead=-1
var last_trick=""
var finished=false
var wins=0
var deals=0
func _ready() -> void:
    setup()
    var s=read_data()
    if (s.get("wins") is int or s.get("wins") is float) and (s.get("deals") is int or s.get("deals") is float):
        if s["wins"]>=0 and s["deals"]>=s["wins"] and s["deals"]<1000000:
            wins=int(s["wins"])
            deals=int(s["deals"])
    dealer=deals%2
    deal()
func deal() -> void:
    stock=R.deck()
    stock.shuffle()
    hands=[[],[]]
    tricks=[0,0]
    finished=false
    lead=-1
    last_trick="Opening melds counted. Non-dealer leads."
    for i in range(12):
        hands[0].append(stock.pop_back())
        hands[1].append(stock.pop_back())
    trump=R.suit(stock[0])
    for p in range(2):
        var m=R.meld(hands[p],trump)
        melds[p]=m["points"]
        meld_notes[p]=", ".join(m["lines"])
    totals=melds.duplicate()
    leader=1-dealer
    start_trick()
    render()
func start_trick() -> void:
    if leader==1 and not finished:
        lead=R.cpu_play(hands[1],-1,trump,stock.is_empty())
        hands[1].erase(lead)
    else:
        lead=-1
func human(c: int) -> void:
    if finished or not c in R.legal(hands[0],lead,trump,stock.is_empty()):
        return
    hands[0].erase(c)
    var other=lead
    var winner=1
    if leader==0:
        other=R.cpu_play(hands[1],c,trump,stock.is_empty())
        hands[1].erase(other)
        winner=1 if R.beats(other,c,trump) else 0
    else:
        winner=0 if R.beats(c,other,trump) else 1
    var p=R.VALUES[R.rank(c)]+R.VALUES[R.rank(other)]
    if stock.is_empty() and hands[0].is_empty() and hands[1].is_empty():
        p+=10
        finished=true
    tricks[winner]+=p
    totals[winner]+=p
    last_trick="%s vs %s · %s +%d" % [R.name_card(c),R.name_card(other),"You" if winner==0 else "CPU",p]
    leader=winner
    if not stock.is_empty():
        hands[winner].append(stock.pop_back())
        hands[1-winner].append(stock.pop_back())
    if finished:
        deals+=1
        if totals[0]>totals[1]:
            wins+=1
        save_data({"wins":wins,"deals":deals})
        last_trick+=" · "+("Tie." if totals[0]==totals[1] else ("You win!" if totals[0]>totals[1] else "Computer wins."))
        lead=-1
    else:
        start_trick()
    render()
func next_deal() -> void:
    dealer=1-dealer
    deal()
func render() -> void:
    clear()
    header("Pinochle Parlor","Single-deck two-hand practice",render)
    label(page,"Trump "+R.SUITS[trump]+" · Stock "+str(stock.size())+" · Wins %d/%d" % [wins,deals],21)
    label(page,"You %d (meld %d) · CPU %d (meld %d)" % [totals[0],melds[0],totals[1],melds[1]],21)
    label(page,last_trick,18)
    label(page,"Your opening melds: "+("None" if meld_notes[0]=="" else meld_notes[0]),16)
    if finished:
        label(page,"Trick points: you %d · CPU %d" % tricks,19)
        btn(page,"Next deal",next_deal)
        return
    label(page,"Your lead" if leader==0 else "Computer led "+R.name_card(lead),24)
    label(page,"Stock open: any card" if not stock.is_empty() else "Stock closed: follow, beat if able, otherwise trump.",17)
    var legal=R.legal(hands[0],lead,trump,stock.is_empty())
    var hand=hands[0].duplicate()
    hand.sort()
    var g=grid(page,3)
    for c in hand:
        btn(g,R.name_card(c),func(): human(c),c in legal,false,22)
    label(page,"A > 10 > K > Q > J > 9. Trump beats another suit. C clubs · D diamonds · H hearts · S spades. Opening meld variant, no auction.",16)
    btn(page,"Redeal",deal)
