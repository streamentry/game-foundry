extends RefCounted
## Post-solve recap text for a completed word ladder. Pure and stateless:
## the route is the start word plus each placed word up to the first blank
## entry; dead ends are shown cards the player never placed.

const Rules=preload("res://scripts/rules.gd")

static func route_words(level:Dictionary,entries:Array)->PackedStringArray:
    var out:PackedStringArray=PackedStringArray()
    out.append(str(level["start"]))
    for v in entries:
        if int(v)==0:break
        out.append(str(level["words"][int(v)-1]))
    return out

static func route_text(level:Dictionary,entries:Array)->String:
    var route:PackedStringArray=route_words(level,entries)
    return str(TranslationServer.translate("Your route: %s.")) % " → ".join(route)

static func dead_end_count(level:Dictionary,entries:Array)->int:
    var used:Dictionary={}
    for v in entries:
        if int(v)!=0:used[int(v)]=true
    var count:int=0
    for i in range(level["words"].size()):
        if not used.has(i+1):count+=1
    return count

static func dead_end_text(count:int)->String:
    if count<=0:return ""
    if count==1:return str(TranslationServer.translate("You stepped past 1 dead-end card."))
    return str(TranslationServer.translate("You stepped past %d dead-end cards.")) % count

static func summary(level:Dictionary,entries:Array)->String:
    if not Rules.complete(level,entries):return ""
    var text:String=route_text(level,entries)
    var dead_ends:String=dead_end_text(dead_end_count(level,entries))
    if dead_ends!="":text+=" "+dead_ends
    return text
