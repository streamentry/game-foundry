extends RefCounted
## Pure hint logic for Vowel Garden (contract in hint_log.gd).
## Mistake: a filled vowel that no accepted word can hold, given the other vowels
## already filled in the same word. Next step: a word with an underscore whose
## accepted completions all agree (deducible), else the word with the fewest
## underscores left. A reveal uses the reference vowel whenever an accepted word
## still allows it, so a player's alternative word is never contradicted.

const Words = preload("res://scripts/accept_words.gd")
const VOWELS := "AEIOU" # z4: not ui
const ORDINALS := ["first", "second", "third", "fourth", "fifth", "sixth",
    "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth"]

static var _accepted: Array = []


## Split a pattern into words; each word lists its blanks with their entry slot.
static func _layout(pattern: String) -> Array:
    var out: Array = []
    var slot := 0
    for text in pattern.split(" ", false):
        var blanks: Array = []
        for i in range(text.length()):
            if text.substr(i, 1) == "_":
                blanks.append({"pos": i, "slot": slot})
                slot += 1
        out.append({"text": text, "blanks": blanks})
    return out


static func _words() -> Array:
    if _accepted.is_empty():
        _accepted = Array(Words.TEXT.replace("\n", " ").split(" ", false))
    return _accepted


## Vowels already filled in this word, keyed by position in the word, skipping `skip`.
static func _given(word: Dictionary, entries: Array, skip: int) -> Dictionary:
    var given := {}
    for blank in word["blanks"]:
        var value := int(entries[int(blank["slot"])])
        if value > 0 and int(blank["slot"]) != skip:
            given[int(blank["pos"])] = VOWELS.substr(value - 1, 1)
    return given


static func _fits(token: String, candidate: String, given: Dictionary) -> bool:
    if token.length() != candidate.length():
        return false
    for i in range(token.length()):
        var letter := candidate.substr(i, 1)
        if token.substr(i, 1) == "_":
            if given.has(i):
                if given[i] != letter:
                    return false
            elif VOWELS.find(letter) < 0:
                return false
        elif token.substr(i, 1) != letter:
            return false
    return true


## Accepted words that fit the word's pattern and the given vowels.
static func _completions(word: Dictionary, given: Dictionary) -> Array:
    var out: Array = []
    for candidate in _words():
        if _fits(str(word["text"]), str(candidate), given):
            out.append(str(candidate))
    return out


## Slot of the first filled vowel that no accepted word can hold, or -1.
static func _mistake(words: Array, entries: Array) -> int:
    for word in words:
        for blank in word["blanks"]:
            var value := int(entries[int(blank["slot"])])
            if value <= 0:
                continue
            var given := _given(word, entries, int(blank["slot"]))
            given[int(blank["pos"])] = VOWELS.substr(value - 1, 1)
            if _completions(word, given).is_empty():
                return int(blank["slot"])
    return -1


static func _tr(text: String) -> String:
    return str(TranslationServer.translate(text))


static func _ordinal(index: int) -> String:
    return _tr(ORDINALS[index]) if index < ORDINALS.size() else str(index + 1)


static func _count_text(n: int) -> String:
    return _tr("one vowel left") if n == 1 else _tr("%d vowels left") % n


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var words := _layout(str(level["pattern"]))
    var bad := _mistake(words, entries)
    if bad >= 0:
        return {"kind": "mistake", "cells": [bad], "area": [bad],
            "text": _tr("This vowel does not fit this word. Tap it to change it.")}
    # Rank each unfinished word: deducible words first, then fewest underscores left.
    var best_word := -1
    var best_forced := false
    var best_open := 1 << 30
    var best_letters := {}
    var best_fits: Array = []
    for w in range(words.size()):
        var word: Dictionary = words[w]
        var open: Array = []
        for blank in word["blanks"]:
            if int(entries[int(blank["slot"])]) == 0:
                open.append(blank)
        if open.is_empty():
            continue
        var fits := _completions(word, _given(word, entries, -1))
        if fits.is_empty():
            continue
        var forced := false
        var letters := {}
        for blank in open:
            var seen := {}
            for candidate in fits:
                seen[str(candidate).substr(int(blank["pos"]), 1)] = true
            letters[int(blank["slot"])] = seen
            if seen.size() == 1:
                forced = true
        var better := best_word < 0 or (forced and not best_forced) \
            or (forced == best_forced and open.size() < best_open)
        if better:
            best_word = w
            best_forced = forced
            best_open = open.size()
            best_letters = letters
            best_fits = fits
    if best_word < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _tr("Every vowel is in place.")}
    var word: Dictionary = words[best_word]
    # Choose the blank: the first deducible one in the word, else the first open one.
    var target := -1
    for blank in word["blanks"]:
        var slot := int(blank["slot"])
        if not best_letters.has(slot):
            continue
        if best_forced and best_letters[slot].size() != 1:
            continue
        target = slot
        break
    var seen: Dictionary = best_letters[target]
    var reference := VOWELS.substr(int(solution[target]) - 1, 1)
    var letter := ""
    if seen.size() == 1:
        letter = seen.keys()[0]
    elif seen.has(reference):
        letter = reference
    else:
        for vowel in ["A", "E", "I", "O", "U"]:
            if seen.has(vowel):
                letter = vowel
                break
    var area: Array = []
    for blank in word["blanks"]:
        area.append(int(blank["slot"]))
    var word_number := _ordinal(best_word)
    var ordinal_in_word := 0
    for blank in word["blanks"]:
        if int(blank["slot"]) == target:
            break
        ordinal_in_word += 1
    var nudge: String
    if best_forced:
        nudge = _tr("Look at the %s word: %s, and one underscore has only one vowel that fits. Tap Hint again to see it.") % [
            word_number, _count_text(best_open)]
    else:
        nudge = _tr("Look at the %s word: %s, the fewest in the phrase. Tap Hint again to see one vowel.") % [
            word_number, _count_text(best_open)]
    var reveal_text := _tr("The %s word's %s underscore is %s.") % [
        word_number, _ordinal(ordinal_in_word), letter]
    return {"kind": "reveal", "cells": [target], "value": VOWELS.find(letter) + 1,
        "area": area, "text": nudge, "reveal_text": reveal_text}
