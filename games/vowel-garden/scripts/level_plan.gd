extends RefCounted
## Idea tags for Vowel Garden boards (QA L5: one new idea at a time).
## ideas_in() reads the board data (its pattern and the accept list), not a table by
## index. tools/levelgen/vowel-garden.py computes the same tags and orders the boards.
## Core features are on most boards, so they are the base game and not tags: two missing
## vowels in one word, a double vowel, and a word of six letters or more.

const Words=preload("res://scripts/accept_words.gd")
const VOWELS:String="AEIOU" # z4: not ui
const IDEA_NAMES:Dictionary={
    "starts_vowel": "a word that starts with a missing vowel", # z4: not ui
    "ends_vowel": "a word that ends with a missing vowel", # z4: not ui
    "ambiguous": "a word with two accepted fills", # z4: not ui
    "dense_7": "seven or more missing vowels", # z4: not ui
    "word_7": "a word of seven or more letters", # z4: not ui
    "three_in_word": "three missing vowels in one word", # z4: not ui
    "given_word": "a word with no missing vowel", # z4: not ui
    "word_8": "a word of eight letters", # z4: not ui
    "dense_9": "nine or more missing vowels", # z4: not ui
    "phrase_6_words": "a phrase of six or more words", # z4: not ui
    "dense_12": "twelve or more missing vowels", # z4: not ui
    "phrase_9_words": "a phrase of nine or more words", # z4: not ui
}

static var _words:PackedStringArray=PackedStringArray()

static func _accept()->PackedStringArray:
    if _words.is_empty():
        _words=Words.TEXT.replace("\n"," ").split(" ",false)
    return _words

static func _fits(token:String,word:String)->bool:
    if token.length()!=word.length():return false
    for i in range(token.length()):
        var t:String=token.substr(i,1)
        var w:String=word.substr(i,1)
        if t=="_":
            if VOWELS.find(w)<0:return false
        elif t!=w:return false
    return true

static func _fill_count(token:String)->int:
    var n:int=0
    for word in _accept():
        if _fits(token,word):n+=1
    return n

## Sorted idea tags used by the board. Core features are not included.
static func ideas_in(level:Dictionary)->Array:
    var pattern:String=str(level.get("pattern",""))
    var found:Array=[]
    var blanks:int=pattern.count("_")
    var words:PackedStringArray=pattern.split(" ",false)
    if blanks>=7:found.append("dense_7")
    if blanks>=9:found.append("dense_9")
    if blanks>=12:found.append("dense_12")
    if words.size()>=6:found.append("phrase_6_words")
    if words.size()>=9:found.append("phrase_9_words")
    for w in words:
        var gaps:int=w.count("_")
        if w.begins_with("_"):found.append("starts_vowel")
        if w.ends_with("_"):found.append("ends_vowel")
        if gaps==0:found.append("given_word")
        if gaps>=3:found.append("three_in_word")
        if w.length()>=7:found.append("word_7")
        if w.length()>=8:found.append("word_8")
        if _fill_count(w)>=2:found.append("ambiguous")
    var unique:Array=[]
    for tag in found:
        if not unique.has(tag):unique.append(tag)
    unique.sort()
    return unique
