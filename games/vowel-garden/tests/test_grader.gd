extends SceneTree
## Independent oracle for the vowel-garden grader. Nothing here calls Rules.complete,
## Rules.reveal or Rules.fill_count to judge a fill: the word set, reveal, acceptance
## and fill count are rebuilt from Words.TEXT in this file and compared with Rules.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Words=preload("res://scripts/accept_words.gd")
const VOWEL_LETTERS:String="AEIOU"

var checks:int=0
var failures:int=0
var oracle_words:Dictionary={}
var near_miss_checked:int=0
var near_miss_accepted:int=0
var disagreements:int=0
var over_two:Array=[]

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func _build_word_set()->void:
    var rx:RegEx=RegEx.new()
    rx.compile("\\S+")
    for m in rx.search_all(Words.TEXT):
        oracle_words[m.get_string()]=true

func _oracle_entries_ok(pattern:String,entries:Array)->bool:
    var blanks:int=0
    for i in range(pattern.length()):
        if pattern.substr(i,1)=="_":blanks+=1
    if entries.size()!=blanks:return false
    for v in entries:
        if typeof(v)!=TYPE_INT or int(v)<0 or int(v)>5:return false
    return true

func _oracle_reveal(pattern:String,entries:Array)->String:
    var out:String=""
    var pos:int=0
    for i in range(pattern.length()):
        var c:String=pattern.substr(i,1)
        if c=="_":
            var id:int=int(entries[pos])
            out+=VOWEL_LETTERS.substr(id-1,1) if id>0 else "_"
            pos+=1
        else:
            out+=c
    return out

func _oracle_accepted(pattern:String,entries:Array)->bool:
    if not _oracle_entries_ok(pattern,entries):return false
    for v in entries:
        if int(v)==0:return false
    var phrase:String=_oracle_reveal(pattern,entries)
    for word in phrase.split(" "):
        if not oracle_words.has(word):return false
    return true

func _oracle_fits(token:String,word:String)->bool:
    if token.length()!=word.length():return false
    for i in range(token.length()):
        var t:String=token.substr(i,1)
        var w:String=word.substr(i,1)
        if t=="_":
            if VOWEL_LETTERS.find(w)<0:return false
        elif t!=w:
            return false
    return true

func _oracle_fill_count(pattern:String)->int:
    var total:int=1
    for token in pattern.split(" "):
        var n:int=0
        for word in oracle_words.keys():
            if _oracle_fits(token,word):n+=1
        total*=n
    return total

func _check_board(index:int)->void:
    var level:Dictionary=Factory.make(index)
    var pattern:String=str(level["pattern"])
    var answer:Array=Factory.reference_solution(index)
    var tag:String="board %d" % index

    # a) authored answer: both accept
    var o_answer:bool=_oracle_accepted(pattern,answer)
    var r_answer:bool=Rules.complete(level,answer)
    expect(o_answer and r_answer,
        "%s a: authored answer oracle=%s rules=%s" % [tag,o_answer,r_answer])

    # b) Rules' alternative fill: both accept, and it differs from the answer
    var alt:Array=Rules.alternative_fill(level,answer)
    if alt.is_empty():
        expect(_oracle_fill_count(pattern)==1,
            "%s b: Rules found no alternative but oracle count is not 1" % tag)
    else:
        var o_alt:bool=_oracle_accepted(pattern,alt)
        var r_alt:bool=Rules.complete(level,alt)
        var differs:bool=str(alt)!=str(answer)
        expect(o_alt and r_alt and differs,
            "%s b: alternative %s oracle=%s rules=%s differs=%s" % [tag,str(alt),o_alt,r_alt,differs])

    # c) every single-slot change to another vowel: oracle and Rules must agree
    var mismatches:int=0
    var first_bad:String=""
    for slot in range(answer.size()):
        for v in range(1,6):
            if v==int(answer[slot]):continue
            var cand:Array=answer.duplicate()
            cand[slot]=v
            var o:bool=_oracle_accepted(pattern,cand)
            var r:bool=Rules.complete(level,cand)
            near_miss_checked+=1
            if o:near_miss_accepted+=1
            if o!=r:
                mismatches+=1
                if first_bad=="":
                    first_bad="slot %d=%d oracle=%s rules=%s" % [slot,v,o,r]
    disagreements+=mismatches
    expect(mismatches==0,
        "%s c: %d near-miss disagreements, first: %s" % [tag,mismatches,first_bad])

    # d) one slot blanked: both must reject
    var blank_bad:int=0
    for slot in range(answer.size()):
        var cand:Array=answer.duplicate()
        cand[slot]=0
        if _oracle_accepted(pattern,cand) or Rules.complete(level,cand):
            blank_bad+=1
    expect(blank_bad==0,
        "%s d: %d blanked-slot cases accepted by oracle or Rules" % [tag,blank_bad])

    # e) oracle fill count equals Rules.fill_count and is at least 1.
    # Boards with more than two fills are reported, not failed: see over_two below.
    var count:int=_oracle_fill_count(pattern)
    var rules_count:int=Rules.fill_count(level)
    expect(count==rules_count and count>=1,
        "%s e: oracle fill count %d, Rules.fill_count %d" % [tag,count,rules_count])
    if count>2:
        over_two.append("%d (%d)" % [index,count])

func _initialize()->void:
    _build_word_set()
    expect(oracle_words.size()>100,"oracle word set loaded from Words.TEXT")
    for index in range(Factory.COUNT):
        _check_board(index)
    # Known exceptions to the two-fill design cap (documented in DESIGN.md): any change fails.
    expect(", ".join(over_two)=="15 (4), 32 (6)","boards over two accepted fills are exactly 15 (4) and 32 (6); got: %s" % ", ".join(over_two))
    print("Grader: %d checks, %d failures" % [checks,failures])
    print("Near-miss cases checked: %d, accepted by oracle: %d, oracle/Rules disagreements: %d" % [near_miss_checked,near_miss_accepted,disagreements])
    print("Boards with more than two accepted fills (index (count)): %s" % ", ".join(over_two))
    quit(0 if failures==0 else 1)
