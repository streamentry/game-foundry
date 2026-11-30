extends RefCounted
const CASES = [{"title":"Tea room","people":["Ada","Ben","Cora"],"x":["Window","Corner","Terrace"],"y":["Mint","Oolong","Rooibos"],"clues":[[0,0,0,0],[0,1,0,1],[0,0,1,1],[1,1,1,0]],"answer":[[0,1,2],[1,2,0]],"text":["Ada is linked to Window.","Ada is linked to Oolong.","Ben is linked to Corner.","Ben is not linked to Mint."]},{"title":"Bookshop","people":["Mira","Noah","Eli"],"x":["Poetry","History","Travel"],"y":["Blue","Green","Red"],"clues":[[0,0,1,2],[0,1,1,0],[1,0,0,1],[0,1,0,2]],"answer":[[0,2,1],[2,0,1]],"text":["Noah is linked to Travel.","Noah is linked to Blue.","Mira is not linked to History.","Mira is linked to Red."]},{"title":"Harbor","people":["June","Owen","Lena"],"x":["Pier","Market","Tower"],"y":["Sketch","Camera","Basket"],"clues":[[0,0,2,2],[0,1,2,0],[0,0,1,0],[0,1,1,1]],"answer":[[1,0,2],[2,1,0]],"text":["Lena is linked to Tower.","Lena is linked to Sketch.","Owen is linked to Pier.","Owen is linked to Camera."]},{"title":"Garden club","people":["Nora","Sam","Iris"],"x":["Rose","Herb","Fern"],"y":["Copper","Clay","Stone"],"clues":[[0,0,0,2],[0,1,0,0],[0,0,1,0],[0,1,1,1]],"answer":[[2,0,1],[0,1,2]],"text":["Nora is linked to Fern.","Nora is linked to Copper.","Sam is linked to Rose.","Sam is linked to Clay."]},{"title":"Museum","people":["Eva","Hugo","Ruth"],"x":["Gallery","Atrium","Cafe"],"y":["Map","Notes","Ticket"],"clues":[[0,0,1,1],[0,1,1,2],[0,0,0,2],[1,1,0,1]],"answer":[[2,1,0],[0,2,1]],"text":["Hugo is linked to Atrium.","Hugo is linked to Ticket.","Eva is linked to Cafe.","Eva is not linked to Notes."]},{"title":"Train","people":["Maya","Leo","Tess"],"x":["North","West","East"],"y":["Tea","Coffee","Water"],"clues":[[0,0,2,2],[0,1,2,2],[1,0,1,0],[0,1,1,0]],"answer":[[0,1,2],[1,0,2]],"text":["Tess is linked to East.","Tess is linked to Water.","Leo is not linked to North.","Leo is linked to Tea."]},{"title":"Craft fair","people":["Alma","Finn","Bea"],"x":["Pottery","Textile","Wood"],"y":["Small","Medium","Large"],"clues":[[0,0,0,0],[0,1,0,1],[1,0,1,1],[1,1,1,0]],"answer":[[0,2,1],[1,2,0]],"text":["Alma is linked to Pottery.","Alma is linked to Medium.","Finn is not linked to Textile.","Finn is not linked to Small."]},{"title":"Evening class","people":["Pia","Max","Rose"],"x":["Music","Art","Writing"],"y":["Mon","Tue","Fri"],"clues":[[0,0,1,0],[0,1,1,0],[1,0,0,2],[0,1,0,2]],"answer":[[1,0,2],[2,0,1]],"text":["Max is linked to Music.","Max is linked to Mon.","Pia is not linked to Writing.","Pia is linked to Fri."]},{"title":"Coast","people":["Seth","Olive","Nina"],"x":["Cove","Dunes","Cliff"],"y":["Book","Hat","Scope"],"clues":[[0,0,2,0],[0,1,2,0],[1,0,1,1],[0,1,1,1]],"answer":[[1,2,0],[2,1,0]],"text":["Nina is linked to Cove.","Nina is linked to Book.","Olive is not linked to Dunes.","Olive is linked to Hat."]},{"title":"Library","people":["Ava","Jules","Ivo"],"x":["Returns","Shelves","Desk"],"y":["Morning","Noon","Evening"],"clues":[[0,0,0,2],[0,1,0,0],[1,0,1,0],[0,1,1,1]],"answer":[[2,1,0],[0,1,2]],"text":["Ava is linked to Desk.","Ava is linked to Morning.","Jules is not linked to Returns.","Jules is linked to Noon."]},{"title":"Market","people":["Hana","Milo","Zoe"],"x":["Fruit","Bread","Flowers"],"y":["Cash","Card","Voucher"],"clues":[[0,0,1,1],[0,1,1,2],[1,0,0,2],[1,1,0,1]],"answer":[[0,1,2],[0,2,1]],"text":["Milo is linked to Bread.","Milo is linked to Voucher.","Hana is not linked to Flowers.","Hana is not linked to Card."]},{"title":"Lodge","people":["Lia","Theo","Eden"],"x":["Pine","Oak","Birch"],"y":["Hike","Read","Draw"],"clues":[[0,0,2,1],[0,1,2,2],[1,0,1,0],[0,1,1,0]],"answer":[[0,2,1],[1,0,2]],"text":["Eden is linked to Oak.","Eden is linked to Draw.","Theo is not linked to Pine.","Theo is linked to Hike."]}]
const PERMS = [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
static func blank() -> Array:
    return [[-1,-1,-1],[-1,-1,-1]]
static func valid(a: Array) -> bool:
    if a.size()!=2:
        return false
    for g in a:
        if not g is Array or g.size()!=3:
            return false
        var seen: Array = []
        for v in g:
            if not (v is int or v is float) or v!=int(v) or v< -1 or v>2:
                return false
            if v>=0:
                if v in seen:
                    return false
                seen.append(v)
    return true
static func satisfies(a: Array,c: Array) -> bool:
    if c[0]==0:
        return a[c[1]][c[2]]==c[3]
    if c[0]==1:
        return a[c[1]][c[2]]!=c[3]
    var p = a[0].find(c[2])
    if p<0:
        return false
    return a[1][p]==c[3] if c[0]==2 else a[1][p]!=c[3]
static func complete(p: Dictionary,a: Array) -> bool:
    if not valid(a) or -1 in a[0] or -1 in a[1]:
        return false
    for c in p["clues"]:
        if not satisfies(a,c):
            return false
    return true
static func count(p: Dictionary) -> int:
    var n = 0
    for a in PERMS:
        for b in PERMS:
            if complete(p,[a,b]):
                n+=1
    return n
static func assign(a: Array,g: int,p: int,v: int) -> Array:
    var b = a.duplicate(true)
    if b[g][p]==v:
        b[g][p]=-1
        return b
    var prior = b[g].find(v)
    if prior>=0:
        b[g][prior]=-1
    b[g][p]=v
    return b
