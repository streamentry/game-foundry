extends RefCounted
const CARDS=[{"month":1,"plant":"Pine","kind":"bright"},{"month":1,"plant":"Pine","kind":"red poem"},{"month":1,"plant":"Pine","kind":"plain"},{"month":1,"plant":"Pine","kind":"plain"},{"month":2,"plant":"Plum","kind":"animal"},{"month":2,"plant":"Plum","kind":"red poem"},{"month":2,"plant":"Plum","kind":"plain"},{"month":2,"plant":"Plum","kind":"plain"},{"month":3,"plant":"Cherry","kind":"bright"},{"month":3,"plant":"Cherry","kind":"red poem"},{"month":3,"plant":"Cherry","kind":"plain"},{"month":3,"plant":"Cherry","kind":"plain"},{"month":4,"plant":"Wisteria","kind":"animal"},{"month":4,"plant":"Wisteria","kind":"ribbon"},{"month":4,"plant":"Wisteria","kind":"plain"},{"month":4,"plant":"Wisteria","kind":"plain"},{"month":5,"plant":"Iris","kind":"animal"},{"month":5,"plant":"Iris","kind":"ribbon"},{"month":5,"plant":"Iris","kind":"plain"},{"month":5,"plant":"Iris","kind":"plain"},{"month":6,"plant":"Peony","kind":"animal"},{"month":6,"plant":"Peony","kind":"blue"},{"month":6,"plant":"Peony","kind":"plain"},{"month":6,"plant":"Peony","kind":"plain"},{"month":7,"plant":"Bush clover","kind":"animal"},{"month":7,"plant":"Bush clover","kind":"ribbon"},{"month":7,"plant":"Bush clover","kind":"plain"},{"month":7,"plant":"Bush clover","kind":"plain"},{"month":8,"plant":"Susuki","kind":"bright"},{"month":8,"plant":"Susuki","kind":"animal"},{"month":8,"plant":"Susuki","kind":"plain"},{"month":8,"plant":"Susuki","kind":"plain"},{"month":9,"plant":"Chrysanthemum","kind":"animal"},{"month":9,"plant":"Chrysanthemum","kind":"blue"},{"month":9,"plant":"Chrysanthemum","kind":"plain"},{"month":9,"plant":"Chrysanthemum","kind":"plain"},{"month":10,"plant":"Maple","kind":"animal"},{"month":10,"plant":"Maple","kind":"blue"},{"month":10,"plant":"Maple","kind":"plain"},{"month":10,"plant":"Maple","kind":"plain"},{"month":11,"plant":"Willow","kind":"rain bright"},{"month":11,"plant":"Willow","kind":"animal"},{"month":11,"plant":"Willow","kind":"ribbon"},{"month":11,"plant":"Willow","kind":"plain"},{"month":12,"plant":"Paulownia","kind":"bright"},{"month":12,"plant":"Paulownia","kind":"plain"},{"month":12,"plant":"Paulownia","kind":"plain"},{"month":12,"plant":"Paulownia","kind":"plain"}]
static func deck() -> Array:
    var d: Array=[]
    for c in range(48):
        d.append(c)
    return d
static func card_name(c: int) -> String:
    var a=CARDS[c]
    return "%02d %s · %s" % [a["month"],a["plant"],a["kind"]]
static func matches(c: int,table: Array) -> Array:
    var a: Array=[]
    for x in table:
        if CARDS[x]["month"]==CARDS[c]["month"]:
            a.append(x)
    return a
static func valid_deal(table: Array) -> bool:
    for c in table:
        if matches(c,table).size()==4:
            return false
    return true
static func capture(c: int,table: Array,taken: Array,choice: int=-1) -> bool:
    var m=matches(c,table)
    if m.is_empty():
        table.append(c)
        return true
    if m.size()==2:
        if not choice in m:
            return false
        m=[choice]
    taken.append(c)
    for x in m:
        table.erase(x)
        taken.append(x)
    return true
static func yaku(taken: Array) -> Dictionary:
    var bright=0
    var rain=false
    var animals=0
    var ribbons=0
    var plain=0
    var red=0
    var blue=0
    for c in taken:
        var k=CARDS[c]["kind"]
        if k=="bright" or k=="rain bright":
            bright+=1
            rain=rain or k=="rain bright"
        elif k=="animal":
            animals+=1
        elif k=="plain":
            plain+=1
        else:
            ribbons+=1
            if k=="red poem":
                red+=1
            if k=="blue":
                blue+=1
    var sets: Array[String]=[]
    var pts=0
    if bright>=5:
        pts+=10
        sets.append("Five brights 10")
    elif bright==4:
        var n=7 if rain else 8
        pts+=n
        sets.append("Four brights %d" % n)
    elif bright==3 and not rain:
        pts+=5
        sets.append("Three brights 5")
    if 20 in taken and 24 in taken and 36 in taken:
        pts+=5
        sets.append("Boar, deer, butterfly 5")
    if red==3:
        pts+=5
        sets.append("Red poetry 5")
    if blue==3:
        pts+=5
        sets.append("Blue ribbons 5")
    if animals>=5:
        pts+=animals-4
        sets.append("Animals %d" % (animals-4))
    if ribbons>=5:
        pts+=ribbons-4
        sets.append("Ribbons %d" % (ribbons-4))
    if plain>=10:
        pts+=plain-9
        sets.append("Plain cards %d" % (plain-9))
    return {"points":pts,"sets":sets}
static func priority(c: int) -> int:
    var k=CARDS[c]["kind"]
    if k=="bright" or k=="rain bright":
        return 5
    if k=="animal":
        return 3
    if k=="plain":
        return 1
    return 2
static func choose_match(c: int,table: Array) -> int:
    var best=-1
    var pts=-1
    for x in matches(c,table):
        if priority(x)>pts:
            best=x
            pts=priority(x)
    return best
static func choose_card(hand: Array,table: Array) -> int:
    var best=-1
    var pts=-1
    for c in hand:
        var m=matches(c,table)
        var p=0
        for x in m:
            p+=priority(x)
        if not m.is_empty():
            p+=priority(c)
        if p>pts:
            best=c
            pts=p
    return best
