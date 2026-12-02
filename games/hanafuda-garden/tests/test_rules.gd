extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    check(R.deck().size()==48,"deck")
    check(R.matches(0,[1,4,3])==[1,3],"month match")
    check(not R.valid_deal([0,1,2,3]),"redeal four")
    var table=[1,2]
    var won: Array=[]
    check(not R.capture(0,table,won),"choice required")
    check(R.capture(0,table,won,1) and table==[2] and won==[0,1],"capture selected pair")
    check(R.yaku([0,8,28])["points"]==5,"three brights")
    check(R.yaku([0,8,28,40,44])["points"]==10,"five brights")
    check(R.yaku([20,24,36])["points"]==5,"animal set")
    check(R.yaku([1,5,9])["points"]==5,"red ribbons")
    check(R.yaku([21,33,37])["points"]==5,"blue ribbons")
    # Bright sets: rain bright only counts toward a four-bright set; three brights with rain score nothing.
    check(R.yaku([0,8,40])["points"]==0,"three brights including rain score zero")
    check(R.yaku([0,8,28,40])["points"]==7,"four brights with rain score seven")
    check(R.yaku([0,8,28,44])["points"]==8,"four brights without rain score eight")
    # Animals: 5 animals = 1 point; adding a sixth animal = 2 points (boar-deer-butterfly needs 36, absent here).
    var animals5=[4,12,16,20,24]
    var animals6=[4,12,16,20,24,29]
    for c in animals6:
        check(R.CARDS[c]["kind"]=="animal","animal fixture id %d" % c)
    check(R.yaku(animals5)["points"]==1,"five animals score one")
    check(R.yaku(animals6)["points"]==2,"six animals score two")
    # Ribbons: 4 ribbon cards plus one red poem = 5 ribbon-type cards -> 1 point (red poem count is 1, no red poetry set).
    var ribbons5=[13,17,25,42,1]
    for c in ribbons5:
        check(R.CARDS[c]["kind"] in ["ribbon","red poem"],"ribbon fixture id %d" % c)
    check(R.yaku(ribbons5)["points"]==1,"five ribbon-type cards score one")
    check(R.yaku(ribbons5)["sets"].size()==1,"five ribbon-type cards form one set")
    # Plain cards: 10 plain = 1 point, 9 plain = 0.
    var plain10=[2,3,6,7,10,11,14,15,18,19]
    for c in plain10:
        check(R.CARDS[c]["kind"]=="plain","plain fixture id %d" % c)
    check(R.yaku(plain10)["points"]==1,"ten plain cards score one")
    check(R.yaku(plain10.slice(0,9))["points"]==0,"nine plain cards score zero")
    # Capture: three matches take all four cards (played card plus three on the table).
    var table3=[1,2,3]
    var taken3: Array=[]
    check(R.capture(0,table3,taken3) and table3.is_empty() and taken3.size()==4 and taken3.has(0) and taken3.has(1) and taken3.has(2) and taken3.has(3),"three matches take all four")
    # Capture: one match takes the pair and leaves the other table cards.
    var table1=[1,4]
    var taken1: Array=[]
    check(R.capture(0,table1,taken1) and table1==[4] and taken1==[0,1],"one match takes the pair")
    # Capture: no match appends the played card to the table and captures nothing.
    var table0=[4]
    var taken0: Array=[]
    check(R.capture(0,table0,taken0) and table0==[4,0] and taken0.is_empty(),"no match appends to table")
    # Capture: two matches with a choice outside the matches is refused and changes nothing.
    var table2=[1,2,4]
    var taken2: Array=[]
    check(not R.capture(0,table2,taken2,4) and table2==[1,2,4] and taken2.is_empty(),"invalid choice leaves state unchanged")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
