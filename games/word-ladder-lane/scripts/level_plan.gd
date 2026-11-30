extends RefCounted
## Idea tags of a board, computed from the board data (L5). A tag is a rule or board
## feature the player meets. Mirrors ideas_of() in tools/levelgen/word-ladder-lane.py;
## the schedule itself is SCHEDULE in that generator.

const VOWELS := "AEIOU" # z4: not ui
## Used by the level-plan tests and the generator only; no player sees these labels.
const IDEA_NAMES := {
    "trap": "a wrong first card: a shown card one letter from START", # z4: not ui
    "trap2": "two wrong first cards", # z4: not ui
    "goal_trap": "a wrong last card: a shown card one letter from GOAL", # z4: not ui
    "goal_trap2": "two wrong last cards", # z4: not ui
    "decoy": "a shown card one letter from a middle rung, off the route", # z4: not ui
    "m4": "4-move ladders", # z4: not ui
    "m5": "5-move ladders", # z4: not ui
    "m6": "6-move ladders", # z4: not ui
    "c6": "6 shown cards", # z4: not ui
    "c7": "7 shown cards", # z4: not ui
    "c8": "8 shown cards", # z4: not ui
    "c9": "9 shown cards", # z4: not ui
    "last": "a ladder step changes the last letter", # z4: not ui
    "vv": "a ladder step changes a vowel to a vowel", # z4: not ui
    "vc": "a ladder step changes a vowel to a consonant", # z4: not ui
    "cv": "a ladder step changes a consonant to a vowel", # z4: not ui
    "dbl": "a ladder card has two matching letters, such as the two Ls in a word", # z4: not ui
}


## The idea tags of one board, in no particular order.
static func ideas_in(level: Dictionary) -> Array:
    var words: Array = level["words"]
    var start := str(level["start"])
    var goal := str(level["goal"])
    var moves := int(level["moves"])
    var route: Array = []
    for step in level["reference"]:
        route.append(str(words[int(step) - 1]))
    var tags := {}
    var ladder: Array = [start]
    ladder.append_array(route)
    for j in range(1, ladder.size()):
        if _has_double(str(ladder[j])):
            tags["dbl"] = true
    for j in range(ladder.size() - 1):
        var a := str(ladder[j])
        var b := str(ladder[j + 1])
        var i := _changed_index(a, b)
        if i == 3:
            tags["last"] = true
        var old_vowel := VOWELS.find(a.substr(i, 1)) >= 0
        var new_vowel := VOWELS.find(b.substr(i, 1)) >= 0
        if old_vowel and new_vowel:
            tags["vv"] = true
        elif old_vowel:
            tags["vc"] = true
        elif new_vowel:
            tags["cv"] = true
    if moves >= 4:
        tags["m4"] = true
    if moves >= 5:
        tags["m5"] = true
    if moves >= 6:
        tags["m6"] = true
    for k in [6, 7, 8, 9]:
        if words.size() >= k:
            tags["c%d" % k] = true
    var traps := 0
    var goal_traps := 0
    var decoy := false
    var mid_rungs: Array = route.slice(0, route.size() - 1)
    for w in words:
        var card := str(w)
        if route.has(card):
            continue
        if _one_letter(start, card):
            traps += 1
        if _one_letter(goal, card):
            goal_traps += 1
        for rung in mid_rungs:
            if _one_letter(str(rung), card):
                decoy = true
    if traps >= 1:
        tags["trap"] = true
    if traps >= 2:
        tags["trap2"] = true
    if goal_traps >= 1:
        tags["goal_trap"] = true
    if goal_traps >= 2:
        tags["goal_trap2"] = true
    if decoy:
        tags["decoy"] = true
    return tags.keys()


static func _changed_index(a: String, b: String) -> int:
    for j in range(mini(a.length(), b.length())):
        if a.substr(j, 1) != b.substr(j, 1):
            return j
    return -1


static func _has_double(word: String) -> bool:
    for i in range(4):
        for j in range(i + 1, 4):
            if word.substr(i, 1) == word.substr(j, 1):
                return true
    return false


static func _one_letter(a: String, b: String) -> bool:
    if a.length() != 4 or b.length() != 4:
        return false
    var count := 0
    for i in range(4):
        if a.substr(i, 1) != b.substr(i, 1):
            count += 1
    return count == 1
