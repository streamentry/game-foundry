extends RefCounted
const CASES = [{"title":"Tea room","people":["Ada","Ben","Cora"],"x":["Window","Corner","Terrace"],"y":["Mint","Oolong","Rooibos"],"clues":[[0,0,0,0],[0,1,0,1],[0,0,1,1],[1,1,1,0]],"answer":[[0,1,2],[1,2,0]],"text":["Ada is linked to Window.","Ada is linked to Oolong.","Ben is linked to Corner.","Ben is not linked to Mint."],"intro":"The tea room's reservation book is missing a line. Restore the three seats and tea orders.","x_label":"Seat","y_label":"Tea"},{"title":"Bookshop","people":["Mira","Noah","Eli"],"x":["Poetry","History","Travel"],"y":["Blue","Green","Red"],"clues":[[0,0,1,2],[0,1,1,0],[1,0,0,1],[0,1,0,2]],"answer":[[0,2,1],[2,0,1]],"text":["Noah is linked to Travel.","Noah is linked to Blue.","Mira is not linked to History.","Mira is linked to Red."],"intro":"Three readers have left their books in a small bookshop. Reconstruct their choices and covers.","x_label":"Book","y_label":"Cover"},{"title":"Harbor","people":["June","Owen","Lena"],"x":["Pier","Market","Tower"],"y":["Sketch","Camera","Basket"],"clues":[[0,0,2,2],[0,1,2,0],[0,0,1,0],[0,1,1,1]],"answer":[[1,0,2],[2,1,0]],"text":["Lena is linked to Tower.","Lena is linked to Sketch.","Owen is linked to Pier.","Owen is linked to Camera."],"intro":"The harbor visitors recorded different stops and belongings. Restore the visitor log.","x_label":"Stop","y_label":"Object"},{"title":"Garden club","people":["Nora","Sam","Iris"],"x":["Rose","Herb","Fern"],"y":["Copper","Clay","Stone"],"clues":[[0,0,0,2],[0,1,0,0],[0,0,1,0],[0,1,1,1]],"answer":[[2,0,1],[0,1,2]],"text":["Nora is linked to Fern.","Nora is linked to Copper.","Sam is linked to Rose.","Sam is linked to Clay."],"intro":"Three gardeners have chosen different plants and containers. Help the secretary restore the labels.","x_label":"Plant","y_label":"Container"},{"title":"Museum","people":["Eva","Hugo","Ruth"],"x":["Gallery","Atrium","Cafe"],"y":["Map","Notes","Ticket"],"clues":[[0,0,1,1],[0,1,1,2],[0,0,0,2],[1,1,0,1]],"answer":[[2,1,0],[0,2,1]],"text":["Hugo is linked to Atrium.","Hugo is linked to Ticket.","Eva is linked to Cafe.","Eva is not linked to Notes."],"intro":"The museum's visitor notes have become separated. Match the visitors, places and objects.","x_label":"Place","y_label":"Object"},{"title":"Train","people":["Maya","Leo","Tess"],"x":["North","West","East"],"y":["Tea","Coffee","Water"],"clues":[[0,0,2,2],[0,1,2,2],[1,0,1,0],[0,1,1,0]],"answer":[[0,1,2],[1,0,2]],"text":["Tess is linked to East.","Tess is linked to Water.","Leo is not linked to North.","Leo is linked to Tea."],"intro":"The conductor remembers three passengers and their drinks. Restore the travel notes.","x_label":"Direction","y_label":"Drink"},{"title":"Craft fair","people":["Alma","Finn","Bea"],"x":["Pottery","Textile","Wood"],"y":["Small","Medium","Large"],"clues":[[0,0,0,0],[0,1,0,1],[1,0,1,1],[1,1,1,0]],"answer":[[0,2,1],[1,2,0]],"text":["Alma is linked to Pottery.","Alma is linked to Medium.","Finn is not linked to Textile.","Finn is not linked to Small."],"intro":"Three makers arrived at the craft fair with different work and sizes. Restore the display list.","x_label":"Craft","y_label":"Size"},{"title":"Evening class","people":["Pia","Max","Rose"],"x":["Music","Art","Writing"],"y":["Mon","Tue","Fri"],"clues":[[0,0,1,0],[0,1,1,0],[1,0,0,2],[0,1,0,2]],"answer":[[1,0,2],[2,0,1]],"text":["Max is linked to Music.","Max is linked to Mon.","Pia is not linked to Writing.","Pia is linked to Fri."],"intro":"The evening-class sign-up sheet is mixed up. Match the students, subjects and days.","x_label":"Class","y_label":"Day"},{"title":"Coast","people":["Seth","Olive","Nina"],"x":["Cove","Dunes","Cliff"],"y":["Book","Hat","Scope"],"clues":[[0,0,2,0],[0,1,2,0],[1,0,1,1],[0,1,1,1]],"answer":[[1,2,0],[2,1,0]],"text":["Nina is linked to Cove.","Nina is linked to Book.","Olive is not linked to Dunes.","Olive is linked to Hat."],"intro":"Three visitors made different stops along the coast. Restore their outing records.","x_label":"Place","y_label":"Object"},{"title":"Library","people":["Ava","Jules","Ivo"],"x":["Returns","Shelves","Desk"],"y":["Morning","Noon","Evening"],"clues":[[0,0,0,2],[0,1,0,0],[1,0,1,0],[0,1,1,1]],"answer":[[2,1,0],[0,1,2]],"text":["Ava is linked to Desk.","Ava is linked to Morning.","Jules is not linked to Returns.","Jules is linked to Noon."],"intro":"The library rota needs its tasks and times restored.","x_label":"Task","y_label":"Time"},{"title":"Market","people":["Hana","Milo","Zoe"],"x":["Fruit","Bread","Flowers"],"y":["Cash","Card","Voucher"],"clues":[[0,0,1,1],[0,1,1,2],[1,0,0,2],[1,1,0,1]],"answer":[[0,1,2],[0,2,1]],"text":["Milo is linked to Bread.","Milo is linked to Voucher.","Hana is not linked to Flowers.","Hana is not linked to Card."],"intro":"Three market visitors chose different stalls and payment methods. Match the receipts.","x_label":"Stall","y_label":"Payment"},{"title":"Lodge","people":["Lia","Theo","Eden"],"x":["Pine","Oak","Birch"],"y":["Hike","Read","Draw"],"clues":[[0,0,2,1],[0,1,2,2],[1,0,1,0],[0,1,1,0]],"answer":[[0,2,1],[1,0,2]],"text":["Eden is linked to Oak.","Eden is linked to Draw.","Theo is not linked to Pine.","Theo is linked to Hike."],"intro":"Three guests at the lodge have different cabins and activities. Restore the guest register.","x_label":"Cabin","y_label":"Activity"}]
const FILES = [{"title":"The last lantern","intro":"The harbor master has three lanterns ready for the evening watch. A page of the delivery ledger has blown into the sea.","x_label":"Pier","y_label":"Lantern","people":["Ada","Ben","Cora","Dara"],"x":["North","South","East","West"],"y":["Amber","Blue","White","Red"],"clues":[[3,0,0,0],[3,0,0,2],[2,0,0,1],[3,0,1,0],[2,0,1,2],[3,0,2,0],[1,0,0,0],[1,0,0,2],[1,0,0,3],[1,0,1,2],[1,0,1,3],[1,0,2,2]],"answer":[[1,0,3,2],[2,1,0,3]],"text":["Pier North is not paired with Amber.","Pier North is not paired with White.","Pier North is paired with Blue.","Pier South is not paired with Amber.","Pier South is paired with White.","Pier East is not paired with Amber.","Ada is not linked to North.","Ada is not linked to East.","Ada is not linked to West.","Ben is not linked to East.","Ben is not linked to West.","Cora is not linked to East."]},{"title":"The forgotten parcel","intro":"Four parcels have arrived at a tiny railway station, but their address slips have fallen loose.","x_label":"Platform","y_label":"Parcel","people":["Mira","Noah","Eli","Iris"],"x":["One","Two","Three","Four"],"y":["Books","Tea","Seeds","Cloth"],"clues":[[3,0,0,0],[3,0,0,2],[2,0,0,1],[3,0,1,0],[2,0,1,2],[2,0,2,0],[1,0,0,0],[1,0,0,1],[1,0,0,3],[1,0,1,0],[1,0,1,1],[1,0,2,0]],"answer":[[2,3,1,0],[0,3,2,1]],"text":["Platform One is not paired with Books.","Platform One is not paired with Seeds.","Platform One is paired with Tea.","Platform Two is not paired with Books.","Platform Two is paired with Seeds.","Platform Three is paired with Books.","Mira is not linked to One.","Mira is not linked to Two.","Mira is not linked to Four.","Noah is not linked to One.","Noah is not linked to Two.","Eli is not linked to One."]},{"title":"The gallery key","intro":"At closing time, the gallery keeper must return each borrowed key to its correct room.","x_label":"Room","y_label":"Key","people":["June","Owen","Lena","Finn"],"x":["Prints","Maps","Glass","Art"],"y":["Brass","Iron","Silver","Copper"],"clues":[[3,0,0,0],[3,0,0,1],[3,0,0,2],[3,0,1,0],[2,0,1,1],[2,0,2,0],[1,0,0,0],[1,0,0,1],[1,0,0,2],[1,0,1,1],[1,0,1,2],[1,0,2,1]],"answer":[[3,0,2,1],[2,3,0,1]],"text":["Room Prints is not paired with Brass.","Room Prints is not paired with Iron.","Room Prints is not paired with Silver.","Room Maps is not paired with Brass.","Room Maps is paired with Iron.","Room Glass is paired with Brass.","June is not linked to Prints.","June is not linked to Maps.","June is not linked to Glass.","Owen is not linked to Maps.","Owen is not linked to Glass.","Lena is not linked to Maps."]},{"title":"The garden ledger","intro":"The allotment secretary has four entries to restore before tomorrow's seed exchange.","x_label":"Plot","y_label":"Plant","people":["Nora","Sam","Iris","Milo"],"x":["A","B","C","D"],"y":["Rose","Mint","Fern","Basil"],"clues":[[3,0,0,0],[3,0,0,1],[2,0,0,2],[3,0,1,1],[2,0,1,0],[2,0,2,1],[1,0,0,1],[1,0,0,2],[1,0,0,3],[1,0,1,1],[1,0,1,3],[1,0,2,1]],"answer":[[0,2,3,1],[2,1,3,0]],"text":["Plot A is not paired with Rose.","Plot A is not paired with Mint.","Plot A is paired with Fern.","Plot B is not paired with Mint.","Plot B is paired with Rose.","Plot C is paired with Mint.","Nora is not linked to B.","Nora is not linked to C.","Nora is not linked to D.","Sam is not linked to B.","Sam is not linked to D.","Iris is not linked to B."]},{"title":"The morning ferry","intro":"A ferry attendant found four unclaimed bags. Match the travelers, their stops and the bags.","x_label":"Stop","y_label":"Bag","people":["Eva","Hugo","Ruth","Pia"],"x":["Bay","Cove","Quay","Point"],"y":["Canvas","Leather","Woven","Paper"],"clues":[[3,0,0,0],[3,0,0,1],[2,0,0,2],[3,0,1,0],[3,0,1,1],[3,0,2,0],[1,0,0,0],[1,0,0,1],[1,0,0,2],[1,0,1,1],[1,0,1,2],[1,0,2,1]],"answer":[[3,0,2,1],[0,2,1,3]],"text":["Stop Bay is not paired with Canvas.","Stop Bay is not paired with Leather.","Stop Bay is paired with Woven.","Stop Cove is not paired with Canvas.","Stop Cove is not paired with Leather.","Stop Quay is not paired with Canvas.","Eva is not linked to Bay.","Eva is not linked to Cove.","Eva is not linked to Quay.","Hugo is not linked to Cove.","Hugo is not linked to Quay.","Ruth is not linked to Cove."]},{"title":"The quiet concert","intro":"The rehearsal schedule was smudged by rain. Reconstruct who played which instrument in each time slot.","x_label":"Time","y_label":"Instrument","people":["Maya","Leo","Tess","Max"],"x":["Nine","Ten","Eleven","Noon"],"y":["Harp","Flute","Violin","Piano"],"clues":[[3,0,0,0],[3,0,0,2],[2,0,0,1],[3,0,1,0],[3,0,1,2],[3,0,2,0],[1,0,0,0],[1,0,0,1],[1,0,0,3],[1,0,1,0],[1,0,1,3],[1,0,2,3]],"answer":[[2,1,0,3],[2,3,1,0]],"text":["Time Nine is not paired with Harp.","Time Nine is not paired with Violin.","Time Nine is paired with Flute.","Time Ten is not paired with Harp.","Time Ten is not paired with Violin.","Time Eleven is not paired with Harp.","Maya is not linked to Nine.","Maya is not linked to Ten.","Maya is not linked to Noon.","Leo is not linked to Nine.","Leo is not linked to Noon.","Tess is not linked to Noon."]},{"title":"The village bakery","intro":"Four orders await collection. The baker remembers details, but the order slips are scrambled.","x_label":"Time","y_label":"Order","people":["Alma","Finn","Bea","Seth"],"x":["Eight","Nine","Ten","Eleven"],"y":["Loaf","Tart","Rolls","Cake"],"clues":[[3,0,0,1],[3,0,0,2],[2,0,0,0],[3,0,1,1],[2,0,1,2],[3,0,2,1],[1,0,0,1],[1,0,0,2],[1,0,0,3],[1,0,1,1],[1,0,1,3],[1,0,2,1]],"answer":[[0,2,3,1],[0,3,1,2]],"text":["Time Eight is not paired with Tart.","Time Eight is not paired with Rolls.","Time Eight is paired with Loaf.","Time Nine is not paired with Tart.","Time Nine is paired with Rolls.","Time Ten is not paired with Tart.","Alma is not linked to Nine.","Alma is not linked to Ten.","Alma is not linked to Eleven.","Finn is not linked to Nine.","Finn is not linked to Eleven.","Bea is not linked to Nine."]},{"title":"The lost notebook","intro":"Four field researchers left their notebooks in different places. Match each person with the location and cover.","x_label":"Place","y_label":"Cover","people":["Pia","Max","Rose","Nina"],"x":["Pond","Hill","Gate","Barn"],"y":["Green","Blue","Red","Tan"],"clues":[[3,0,0,0],[3,0,0,1],[2,0,0,2],[3,0,1,0],[2,0,1,1],[2,0,2,0],[1,0,0,0],[1,0,0,2],[1,0,0,3],[1,0,1,0],[1,0,1,2],[1,0,2,2]],"answer":[[1,3,0,2],[1,3,2,0]],"text":["Place Pond is not paired with Green.","Place Pond is not paired with Blue.","Place Pond is paired with Red.","Place Hill is not paired with Green.","Place Hill is paired with Blue.","Place Gate is paired with Green.","Pia is not linked to Pond.","Pia is not linked to Gate.","Pia is not linked to Barn.","Max is not linked to Pond.","Max is not linked to Gate.","Rose is not linked to Gate."]},{"title":"The coastal post","intro":"The afternoon mail has four deliveries, each carried by a different volunteer.","x_label":"Route","y_label":"Letter","people":["Seth","Olive","Nina","Ava"],"x":["Cliff","Dunes","Cove","Town"],"y":["Invite","Map","News","Card"],"clues":[[3,0,0,0],[3,0,0,1],[3,0,0,2],[3,0,1,0],[2,0,1,1],[3,0,2,0],[1,0,0,1],[1,0,0,2],[1,0,0,3],[1,0,1,1],[1,0,1,3],[1,0,2,1]],"answer":[[0,2,3,1],[3,2,0,1]],"text":["Route Cliff is not paired with Invite.","Route Cliff is not paired with Map.","Route Cliff is not paired with News.","Route Dunes is not paired with Invite.","Route Dunes is paired with Map.","Route Cove is not paired with Invite.","Seth is not linked to Dunes.","Seth is not linked to Cove.","Seth is not linked to Town.","Olive is not linked to Dunes.","Olive is not linked to Town.","Nina is not linked to Dunes."]},{"title":"The library evening","intro":"Four volunteers have arranged the library's evening activities. The schedule needs to be reconstructed.","x_label":"Room","y_label":"Activity","people":["Ava","Jules","Ivo","Hana"],"x":["Oak","Pine","Elm","Ash"],"y":["Poetry","Chess","Maps","Art"],"clues":[[3,0,0,0],[3,0,0,2],[2,0,0,1],[3,0,1,0],[3,0,1,2],[3,0,2,0],[1,0,0,0],[1,0,0,2],[1,0,0,3],[1,0,1,2],[1,0,1,3],[1,0,2,3]],"answer":[[1,0,2,3],[3,1,2,0]],"text":["Room Oak is not paired with Poetry.","Room Oak is not paired with Maps.","Room Oak is paired with Chess.","Room Pine is not paired with Poetry.","Room Pine is not paired with Maps.","Room Elm is not paired with Poetry.","Ava is not linked to Oak.","Ava is not linked to Elm.","Ava is not linked to Ash.","Jules is not linked to Elm.","Jules is not linked to Ash.","Ivo is not linked to Ash."]},{"title":"The tea merchant","intro":"The tea merchant has misplaced the labels for four carefully packed orders.","x_label":"Tin","y_label":"Tea","people":["Hana","Milo","Zoe","Theo"],"x":["Round","Tall","Square","Small"],"y":["Mint","Black","Green","White"],"clues":[[3,0,0,1],[3,0,0,2],[2,0,0,0],[3,0,1,2],[2,0,1,1],[2,0,2,2],[1,0,0,1],[1,0,0,2],[1,0,0,3],[1,0,1,2],[1,0,1,3],[1,0,2,3]],"answer":[[0,1,2,3],[0,1,2,3]],"text":["Tin Round is not paired with Black.","Tin Round is not paired with Green.","Tin Round is paired with Mint.","Tin Tall is not paired with Green.","Tin Tall is paired with Black.","Tin Square is paired with Green.","Hana is not linked to Tall.","Hana is not linked to Square.","Hana is not linked to Small.","Milo is not linked to Square.","Milo is not linked to Small.","Zoe is not linked to Small."]},{"title":"The mountain cabin","intro":"At dusk four hikers return to the lodge. Reconstruct their routes and the objects they brought back.","x_label":"Trail","y_label":"Object","people":["Lia","Theo","Eden","Ada"],"x":["Birch","Pine","Oak","Fir"],"y":["Leaf","Stone","Sketch","Cone"],"clues":[[3,0,0,0],[3,0,0,1],[2,0,0,2],[3,0,1,0],[3,0,1,1],[3,0,2,0],[1,0,0,0],[1,0,0,1],[1,0,0,3],[1,0,1,0],[1,0,1,1],[1,0,2,0]],"answer":[[2,3,1,0],[1,0,3,2]],"text":["Trail Birch is not paired with Leaf.","Trail Birch is not paired with Stone.","Trail Birch is paired with Sketch.","Trail Pine is not paired with Leaf.","Trail Pine is not paired with Stone.","Trail Oak is not paired with Leaf.","Lia is not linked to Birch.","Lia is not linked to Pine.","Lia is not linked to Fir.","Theo is not linked to Birch.","Theo is not linked to Pine.","Eden is not linked to Birch."]}]
const PERMS = [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
const PERMS4 = [[0,1,2,3],[0,1,3,2],[0,2,1,3],[0,2,3,1],[0,3,1,2],[0,3,2,1],[1,0,2,3],[1,0,3,2],[1,2,0,3],[1,2,3,0],[1,3,0,2],[1,3,2,0],[2,0,1,3],[2,0,3,1],[2,1,0,3],[2,1,3,0],[2,3,0,1],[2,3,1,0],[3,0,1,2],[3,0,2,1],[3,1,0,2],[3,1,2,0],[3,2,0,1],[3,2,1,0]]
static func catalog() -> Array:
    return CASES+FILES
static func blank(n: int=3) -> Array:
    var a: Array=[]
    a.resize(n)
    a.fill(-1)
    return [a,a.duplicate()]
static func valid(a: Array,n: int=3) -> bool:
    if a.size()!=2 or n<3 or n>4:
        return false
    for g in a:
        if not g is Array or g.size()!=n:
            return false
        var seen: Array=[]
        for v in g:
            if not (v is int or v is float) or v!=int(v) or v< -1 or v>=n:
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
    var p=a[0].find(c[2])
    if p<0:
        return false
    return a[1][p]==c[3] if c[0]==2 else a[1][p]!=c[3]
static func complete(p: Dictionary,a: Array) -> bool:
    if not valid(a,p["people"].size()) or -1 in a[0] or -1 in a[1]:
        return false
    for c in p["clues"]:
        if not satisfies(a,c):
            return false
    return true
static func matching(p: Dictionary,a: Array,ignored_clue: int=-1) -> Array:
    var n=p["people"].size()
    if not valid(a,n):
        return []
    var permutations=PERMS if n==3 else PERMS4
    var out: Array=[]
    for x in permutations:
        for y in permutations:
            var candidate=[x,y]
            var ok=true
            for g in range(2):
                for i in range(n):
                    if a[g][i]!=-1 and a[g][i]!=candidate[g][i]:
                        ok=false
                        break
                if not ok:
                    break
            if not ok:
                continue
            for k in range(p["clues"].size()):
                if k!=ignored_clue and not satisfies(candidate,p["clues"][k]):
                    ok=false
                    break
            if ok:
                out.append(candidate)
    return out
static func count(p: Dictionary) -> int:
    return matching(p,blank(p["people"].size())).size()
static func assign(a: Array,g: int,p: int,v: int) -> Array:
    var b=a.duplicate(true)
    if b[g][p]==v:
        b[g][p]=-1
        return b
    var prior=b[g].find(v)
    if prior>=0:
        b[g][prior]=-1
    b[g][p]=v
    return b
static func deduction(p: Dictionary,a: Array) -> Dictionary:
    var n=p["people"].size()
    if complete(p,a):
        return {"kind":"solved"}
    var solutions=matching(p,a)
    if solutions.is_empty():
        return {"kind":"conflict"}
    # First prefer a direct fact, then a logical implication supported by the full clue set.
    for k in range(p["clues"].size()):
        var c=p["clues"][k]
        if c[0]==0 and a[c[1]][c[2]]==-1:
            return {"kind":"direct","group":c[1],"person":c[2],"value":c[3],"clue":k}
    for g in range(2):
        for i in range(n):
            if a[g][i]!=-1:
                continue
            var v=solutions[0][g][i]
            var forced=true
            for s in solutions:
                if s[g][i]!=v:
                    forced=false
                    break
            if forced:
                return {"kind":"deduced","group":g,"person":i,"value":v}
    return {"kind":"review"}
# Clue indices (ascending) whose removal would let person i take a value other than v in group g.
static func supporting_clues(p: Dictionary,a: Array,g: int,i: int,v: int) -> Array:
    var out: Array=[]
    for k in range(p["clues"].size()):
        for s in matching(p,a,k):
            if s[g][i]!=v:
                out.append(k)
                break
    return out
