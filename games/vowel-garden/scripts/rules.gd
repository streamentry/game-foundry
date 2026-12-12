extends RefCounted
## A,E,I,O,U fill the missing-vowel positions of a short original phrase.
## A fill is accepted when every completed word is in the curated accept list
## (accept_words.gd). Words are checked one at a time, so any valid combination
## is accepted; the authored answer is always one of them.

const Words=preload("res://scripts/accept_words.gd")
const VOWELS:String="AEIOU" # z4: not ui
const STATUS_DONE:String="The phrase is complete. Well done!"

static var _accept:Dictionary={}
static var _ordered:Array=[]

static func _load()->void:
    if not _accept.is_empty():return
    for word in Words.TEXT.replace("\n"," ").split(" ",false):
        _accept[word]=true
        _ordered.append(word)

static func blank(level:Dictionary)->Array:
    var out:Array=[]
    out.resize(int(level["size"]))
    out.fill(0)
    return out

static func valid_level(level:Dictionary)->bool:
    if typeof(level.get("pattern"))!=TYPE_STRING or int(level.get("size",-1))<4:
        return false
    var slots:int=0
    for ch in str(level["pattern"]):
        if ch=="_":slots+=1
        elif ch!=" " and (ch<"A" or ch>"Z"):return false
    return slots==int(level["size"]) and slots<=16

static func valid_entries(level:Dictionary,raw:Variant)->bool:
    if typeof(raw)!=TYPE_ARRAY or raw.size()!=int(level["size"]):return false
    for v in raw:
        if typeof(v) not in [TYPE_INT,TYPE_FLOAT]:return false
        var n:float=float(v)
        if not is_finite(n) or floorf(n)!=n or n<0.0 or n>5.0:return false
    return true

static func reveal(level:Dictionary,entries:Array)->String:
    if not valid_entries(level,entries):return ""
    var out:String=""
    var pos:int=0
    for ch in str(level["pattern"]):
        if ch=="_":
            var id:int=int(entries[pos])
            out+=VOWELS[id-1] if id>0 else "_"
            pos+=1
        else:out+=ch
    return out

## True when every word is filled and every completed word is in the accept list.
static func complete(level:Dictionary,entries:Array)->bool:
    if not valid_entries(level,entries) or entries.has(0):return false
    _load()
    for word in reveal(level,entries).split(" "):
        if not _accept.has(word):return false
    return true

## Reading-order indices of filled words that are not on the accept list.
## Judged only when every slot holds a vowel; a part-filled phrase returns an empty array.
static func unaccepted_words(level:Dictionary,entries:Array)->Array:
    if not valid_entries(level,entries) or entries.has(0):return []
    _load()
    var out:Array=[]
    var words:Array=reveal(level,entries).split(" ",false)
    for k in range(words.size()):
        if not _accept.has(words[k]):out.append(k)
    return out

static func status(level:Dictionary,entries:Array)->String:
    if complete(level,entries):return str(TranslationServer.translate(STATUS_DONE))
    if not valid_entries(level,entries):return str(TranslationServer.translate("Use only A E I O U at the missing positions."))
    var filled:int=0
    for v in entries:
        if int(v)>0:filled+=1
    var format:String=str(TranslationServer.translate("%d/%d vowels added. The topic is %s."))
    return format%[filled,int(level["size"]),str(level["theme"])]

static func _fits(token:String,word:String)->bool:
    if token.length()!=word.length():return false
    for i in range(token.length()):
        var t:String=token.substr(i,1)
        var w:String=word.substr(i,1)
        if t=="_":
            if VOWELS.find(w)<0:return false
        elif t!=w:return false
    return true

## Exact number of valid fills. Words fill independently, so the count is the
## product over the pattern's words of the accept words that fit each one.
static func fill_count(level:Dictionary)->int:
    if not valid_level(level):return 0
    _load()
    var total:int=1
    for token in str(level["pattern"]).split(" "):
        var n:int=0
        for word in _ordered:
            if _fits(token,word):n+=1
        total*=n
    return total

## Capped fill count, kept for the existing test API.
static func count_solutions(level:Dictionary,limit:int=2)->int:
    return mini(fill_count(level),limit)

## Another accepted fill that changes one word, or an empty array if none exists.
static func alternative_fill(level:Dictionary,answer:Array)->Array:
    if not complete(level,answer):return []
    _load()
    var words:Array=reveal(level,answer).split(" ")
    var tokens:Array=str(level["pattern"]).split(" ")
    var slot_start:int=0
    for k in range(tokens.size()):
        var token:String=tokens[k]
        var blanks:int=token.count("_")
        for word in _ordered:
            if word!=words[k] and _fits(token,word):
                var entries:Array=answer.duplicate()
                var slot:int=slot_start
                for i in range(token.length()):
                    if token.substr(i,1)=="_":
                        entries[slot]=VOWELS.find(word.substr(i,1))+1
                        slot+=1
                return entries
        slot_start+=blanks
    return []
