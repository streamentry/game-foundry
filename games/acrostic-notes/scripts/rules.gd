extends RefCounted
const PUZZLES = [{"phrase":"A LITTLE PATIENCE OPENS MANY DOORS.","items":[{"answer":"PLANET","clue":"World orbiting a star","positions":[9,2,0,14,7,4]},{"answer":"STONE","clue":"Piece of rock","positions":[22,5,18,21,13]},{"answer":"DOOR","clue":"Hinged entrance","positions":[29,30,31,32]},{"answer":"MAP","clue":"Drawing of an area","positions":[24,10,19]}]},{"phrase":"SMALL STEPS MAKE DISTANT HILLS FEEL NEAR.","items":[{"answer":"HILLS","clue":"Rounded rises in land","positions":[25,18,3,4,0]},{"answer":"STEPS","clue":"Movements made on foot","positions":[6,7,8,9,10]},{"answer":"NEAR","clue":"Opposite of far","positions":[22,15,2,39]}]},{"phrase":"QUIET MORNINGS LEAVE ROOM FOR WONDER.","items":[{"answer":"QUIET","clue":"With little noise","positions":[0,1,2,3,4]},{"answer":"ROOM","clue":"Space enclosed by walls","positions":[8,7,22,6]},{"answer":"WONDER","clue":"Feeling of amazement","positions":[30,23,9,33,16,21]},{"answer":"LEAF","clue":"Green part of a plant","positions":[15,19,17,26]}]},{"phrase":"A KIND WORD CAN BRIGHTEN A CLOUDY DAY.","items":[{"answer":"CLOUD","clue":"Mass of visible water droplets","positions":[12,28,8,30,5]},{"answer":"WORD","clue":"Unit of language","positions":[7,29,9,10]},{"answer":"BRIGHT","clue":"Full of light","positions":[16,17,3,19,20,21]},{"answer":"DAY","clue":"Period between nights","positions":[31,0,32]}]},{"phrase":"THE BEST JOURNEYS BEGIN WITH CURIOSITY.","items":[{"answer":"JOURNEY","clue":"Travel from one place to another","positions":[9,10,11,12,13,2,15]},{"answer":"BEST","clue":"Highest in quality","positions":[4,5,6,0]},{"answer":"BEGIN","clue":"Start","positions":[18,14,20,21,22]},{"answer":"CURIOSITY","clue":"Desire to know","positions":[29,30,31,25,33,16,32,7,37]}]},{"phrase":"RAIN ON THE ROOF MAKES ITS OWN MUSIC.","items":[{"answer":"RAIN","clue":"Water falling from clouds","positions":[0,1,2,3]},{"answer":"ROOF","clue":"Top covering of a building","positions":[12,5,13,15]},{"answer":"MUSIC","clue":"Organized sound","positions":[17,32,21,23,35]},{"answer":"STONE","clue":"Hard mineral material","positions":[25,8,14,6,10]}]},{"phrase":"EVERY GARDEN GROWS AT ITS OWN PACE.","items":[{"answer":"GARDEN","clue":"Plot for growing plants","positions":[6,7,3,9,0,11]},{"answer":"GROWS","clue":"Increases in size","positions":[13,8,15,16,17]},{"answer":"PACE","clue":"Speed of movement","positions":[30,19,32,2]},{"answer":"EVERY","clue":"Each without exception","positions":[10,1,33,14,4]}]},{"phrase":"A SHARED MEAL TURNS A HOUSE INTO A HOME.","items":[{"answer":"MEAL","clue":"Food eaten at one time","positions":[9,6,0,12]},{"answer":"HOUSE","clue":"Building to live in","positions":[3,23,15,2,10]},{"answer":"HOME","clue":"Place of belonging","positions":[22,31,37,26]},{"answer":"SHARED","clue":"Used together","positions":[18,35,4,5,38,7]}]},{"phrase":"LOOK CLOSELY AND ORDINARY THINGS SHINE.","items":[{"answer":"LOOK","clue":"Direct your eyes","positions":[0,1,2,3]},{"answer":"SHINE","clue":"Give off light","positions":[8,27,20,14,9]},{"answer":"THINGS","clue":"Objects or matters","positions":[26,34,28,21,30,31]},{"answer":"CLOSE","clue":"Near in space","positions":[5,6,7,33,37]}]},{"phrase":"THE SEA KEEPS ITS STORIES IN THE SAND.","items":[{"answer":"SEA","clue":"Large body of salt water","positions":[4,2,6]},{"answer":"STORIES","clue":"Accounts of events","positions":[12,0,20,21,14,5,16]},{"answer":"SAND","clue":"Tiny grains on a beach","positions":[18,34,27,36]},{"answer":"KEEP","clue":"Hold on to","positions":[8,9,10,11]}]},{"phrase":"REST IS A PART OF THE PATH, NOT ITS END.","items":[{"answer":"REST","clue":"Time away from activity","positions":[0,1,2,3]},{"answer":"PATH","clue":"Route to walk","positions":[10,8,13,19]},{"answer":"PART","clue":"Portion of a whole","positions":[22,11,12,18]},{"answer":"END","clue":"Final point","positions":[20,28,38]}]},{"phrase":"A GENTLE BREEZE CARRIES THE SCENT OF SPRING.","items":[{"answer":"BREEZE","clue":"Light wind","positions":[9,10,3,7,13,11]},{"answer":"SCENT","clue":"Distinctive smell","positions":[22,16,12,4,5]},{"answer":"SPRING","clue":"Season after winter","positions":[28,38,18,20,31,2]},{"answer":"GENTLE","clue":"Not harsh","positions":[42,14,41,24,6,21]}]}]
const LETTERS="ABCDEFGHIJKLMNOPQRSTUVWXYZ"
static func blank(p: Dictionary) -> Array:
    var a: Array=[]
    for item in p["items"]:
        a.append("")
    return a
static func valid(p: Dictionary,a: Array) -> bool:
    if a.size()!=p["items"].size():
        return false
    for i in range(a.size()):
        if not a[i] is String or a[i].length()>p["items"][i]["answer"].length():
            return false
        for c in a[i]:
            if not c in LETTERS:
                return false
    return true
static func reveal(p: Dictionary,a: Array) -> String:
    var result: Array=[]
    for c in p["phrase"]:
        result.append(c)
    for i in range(p["items"].size()):
        var positions=p["items"][i]["positions"]
        for j in range(positions.size()):
            result[positions[j]]=a[i][j] if j<a[i].length() else "·"
    return "".join(result)
## The phrase with every letter A-Z shown as a middle dot; spaces and punctuation kept.
static func shape(phrase: String) -> String:
    var result: Array=[]
    for c in phrase:
        result.append("·" if c in LETTERS else c)
    return "".join(result)
static func complete(p: Dictionary,a: Array) -> bool:
    if not valid(p,a):
        return false
    for i in range(a.size()):
        if a[i]!=p["items"][i]["answer"]:
            return false
    return true
## Gentle hint for item i: keep the longest correct prefix of a[i], drop any wrong
## letters after it, and append the next correct letter. Returns the answer unchanged when done.
static func hint(p: Dictionary, a: Array, i: int) -> String:
    var answer: String = p["items"][i]["answer"]
    var typed: String = a[i]
    if typed == answer:
        return answer
    var n := 0
    while n < typed.length() and n < answer.length() and typed.substr(n, 1) == answer.substr(n, 1):
        n += 1
    return answer.substr(0, n + 1)
## Index of the linked slot whose centre x is nearest to x (ties go to the lower index), or -1.
static func nearest_linked(centers: Array, linked: Array, x: float) -> int:
    var best := -1
    var best_d := INF
    for i in centers.size():
        if not linked[i]:
            continue
        var d := absf(float(centers[i]) - x)
        if d < best_d:
            best_d = d
            best = i
    return best
static func valid_fixture(p: Dictionary) -> bool:
    var used: Array=[]
    for item in p["items"]:
        if item["answer"].length()!=item["positions"].size():
            return false
        for i in range(item["positions"].size()):
            var n=item["positions"][i]
            if n<0 or n>=p["phrase"].length() or n in used or p["phrase"][n]!=item["answer"][i]:
                return false
            used.append(n)
    return true
