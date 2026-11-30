extends "res://scripts/ui.gd"
const R = preload("res://scripts/rules.gd")
var rng = RandomNumberGenerator.new()
var scores = [0,0]
var cpu = true
var turn = 0
var dice: Array = []
var left = 6
var mask = 0
var points = 0
var note = "Roll to begin."
func _ready() -> void:
    setup()
    rng.randomize()
    var s = read_data()
    if R.valid_save(s):
        scores = [int(s["scores"][0]),int(s["scores"][1])]
        turn = int(s["turn"])
        cpu = s["cpu"]
    render()
func done() -> bool:
    return scores[0]>=R.TARGET or scores[1]>=R.TARGET
func persist() -> void:
    save_data({"scores":scores,"turn":turn,"cpu":cpu})
func restart(v: bool) -> void:
    scores = [0,0]
    cpu = v
    turn = 0
    dice.clear()
    left = 6
    mask = 0
    points = 0
    note = "New table."
    persist()
    render()
func random_dice(n: int) -> Array:
    var a: Array = []
    for i in range(n):
        a.append(rng.randi_range(1,6))
    return a
func end_turn(p: int, message: String) -> void:
    scores[turn]+=p
    note = message
    dice.clear()
    points = 0
    mask = 0
    left = 6
    if done():
        note += " Player %d wins!" % (turn+1)
    else:
        turn = 1-turn
    persist()
func roll() -> void:
    if done() or not dice.is_empty() or (cpu and turn==1):
        return
    dice = random_dice(left)
    mask = 0
    if R.best(dice)["score"]==0:
        end_turn(0,"Farkle! Turn points lost.")
    else:
        note = "Choose scoring dice."
    render()
func pick(i: int) -> void:
    mask ^= 1<<i
    render()
func keep(bank: bool) -> void:
    var a = R.subset(dice,mask)
    var p = R.score(a)
    if p==0 or done():
        return
    points+=p
    if bank:
        end_turn(points,"Banked %d." % points)
    else:
        left = R.remaining(dice.size(),a.size())
        dice.clear()
        mask = 0
        note = "Hot dice! Roll six." if left==6 else "Kept %d. Roll again." % p
    render()
func opponent() -> void:
    if not cpu or turn!=1 or done():
        return
    var p = 0
    var n = 6
    var log: Array[String] = []
    for i in range(100):
        var d = random_dice(n)
        var b = R.best(d)
        log.append(str(d))
        if b["score"]==0:
            end_turn(0,"Computer: %s — Farkle." % ", ".join(log))
            render()
            return
        p+=b["score"]
        n = R.remaining(n,R.subset(d,b["mask"]).size())
        if p>=500 or scores[1]+p>=R.TARGET or n<=2:
            break
    end_turn(p,"Computer: %s — banked %d." % [", ".join(log),p])
    render()
func render() -> void:
    clear()
    header("Farkle Table","First to 10,000 · local play",render)
    var top = row(page)
    btn(top,"Vs computer",func(): restart(true),true,cpu)
    btn(top,"Two players",func(): restart(false),true,not cpu)
    label(page,"Player 1: %d   %s: %d" % [scores[0],"CPU" if cpu else "Player 2",scores[1]],23)
    label(page,"Turn %d · kept %d" % [turn+1,points],24)
    if not dice.is_empty():
        var g = grid(page,3)
        for i in range(dice.size()):
            var marked = (mask & (1<<i))!=0
            btn(g,str(dice[i])+(" ✓" if marked else ""),func(): pick(i),not done(),marked,30)
    var pending = R.score(R.subset(dice,mask))
    label(page,"Selected: %d" % pending)
    label(page,note)
    if cpu and turn==1 and not done():
        btn(page,"Computer turn",opponent)
    else:
        btn(page,"Roll %d dice" % left,roll,not done() and dice.is_empty())
        var r = row(page)
        btn(r,"Keep & roll",func(): keep(false),pending>0 and not done())
        btn(r,"Bank %d" % (points+pending),func(): keep(true),pending>0 and not done(),true)
    label(page,"1 = 100, 5 = 50. Triples score face × 100 (ones = 1000). Four/five/six multiply by 2/3/4. Straight or three pairs = 1500.",17)
