extends RefCounted
## Pure hint logic for Ripple Rooms (contract in hint_log.gd).
## Mistakes first: a digit that differs from the solution. Otherwise the empty
## square with the fewest digits still possible (not used in its room, and not
## within distance k of the same digit in its row or column). Ties go to the room
## with fewer empty squares, then to the earlier square.

const Rules = preload("res://scripts/rules.gd")
const SIZE: int = 4


## Flat next step for the board. `solution` is Factory.reference_solution().
@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var given: Array = Rules.blank(level)
    for i in range(entries.size()):
        if int(given[i]) == 0 and int(entries[i]) != 0 and int(entries[i]) != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This number does not belong here. Select it, then tap another number or Erase.")}
    var best := -1
    var best_options: Array = []
    var best_room_empty := 0
    for i in range(entries.size()):
        if int(given[i]) != 0 or int(entries[i]) != 0:
            continue
        var options := _options(level, entries, i)
        var room_empty := _empty_in_room(level, entries, _room_of(level, i))
        var fewer := options.size() < best_options.size()
        var same_but_tighter := options.size() == best_options.size() and room_empty < best_room_empty
        if best < 0 or fewer or same_but_tighter:
            best = i
            best_options = options
            best_room_empty = room_empty
    if best < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place.")}
    var room: Array = level["rooms"][_room_of(level, best)]
    var area: Array = []
    for p in room:
        area.append(int(p))
    var value := int(solution[best])
    return {"kind": "reveal", "cells": [best], "value": value, "area": area,
        "text": "%s %s" % [_reason(level, entries, best, best_options), _t("Tap Hint again to see it.")],
        "reveal_text": _t("Row %d, column %d is %d.") % [best / SIZE + 1, best % SIZE + 1, value]}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Digits 1..room size that this square can still take.
static func _options(level: Dictionary, entries: Array, index: int) -> Array:
    var room: Array = level["rooms"][_room_of(level, index)]
    var out: Array = []
    for v in range(1, room.size() + 1):
        if not _room_has(entries, room, v) and not _blocked(entries, index, v):
            out.append(v)
    return out


static func _room_of(level: Dictionary, index: int) -> int:
    for r in range(level["rooms"].size()):
        if level["rooms"][r].has(index):
            return r
    return -1


static func _room_has(entries: Array, room: Array, v: int) -> bool:
    for p in room:
        if int(entries[int(p)]) == v:
            return true
    return false


static func _empty_in_room(level: Dictionary, entries: Array, room: int) -> int:
    var count := 0
    for p in level["rooms"][room]:
        if int(entries[int(p)]) == 0:
            count += 1
    return count


## True when the same digit v sits in this square's row or column within distance v.
@warning_ignore("integer_division")
static func _blocked(entries: Array, index: int, v: int) -> bool:
    var row: int = index / SIZE
    var col: int = index % SIZE
    for k in range(SIZE):
        var in_row: int = row * SIZE + k
        var in_col: int = k * SIZE + col
        if in_row != index and int(entries[in_row]) == v and absi(k - col) <= v:
            return true
        if in_col != index and int(entries[in_col]) == v and absi(k - row) <= v:
            return true
    return false


## Plain-words reason that names the room (and the row or column when that is what narrows it).
static func _reason(level: Dictionary, entries: Array, index: int, options: Array) -> String:
    var r: int = _room_of(level, index)
    var room: Array = level["rooms"][r]
    var letter := char(65 + r)
    var used: Array = []
    for p in room:
        if int(entries[int(p)]) != 0:
            used.append(int(entries[int(p)]))
    used.sort()
    if _empty_in_room(level, entries, r) == 1 and options.size() == 1:
        return _t("Look at room %s: it has %d squares and already uses %s, so its last square is %d.") % [
            letter, room.size(), _join(used, _t("and")), int(options[0])]
    if options.size() == 1:
        return _t("Look at room %s: this square can only be %d, because the same digit is too close in its row or column.") % [
            letter, int(options[0])]
    return _t("Look at room %s: only %d numbers still fit this square, one of the fewest of any empty square.") % [
        letter, options.size()]


static func _join(values: Array, word: String) -> String:
    var out := ""
    for i in range(values.size()):
        if i == 0:
            out = str(values[i])
        elif i == values.size() - 1:
            out += " %s %s" % [word, str(values[i])]
        else:
            out += ", %s" % str(values[i])
    return out
