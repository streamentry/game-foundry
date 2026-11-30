extends RefCounted
## Pure hint logic for Sliding Tiles (contract in hint_log.gd).
## The next step is the first slide on a shortest path from the CURRENT
## arrangement to the goal. Sliding Tiles has no wrong marks, so a hint is never
## a "mistake". The search is IDA* with Manhattan distance plus linear conflict;
## both are admissible, so the path it returns is optimal.

const FOUND := -1
const UNREACHED := 1 << 30
const SEARCH_LIMIT := 80


## Hint for the board `entries` against the goal arrangement `solution`.
static func next_hint(_level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    if entries == solution:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every tile is already in order.")}
    var path := solve(entries, solution)
    if path.is_empty():
        return {"kind": "none", "cells": [], "area": [], "text": _t("This arrangement has no route home.")}
    var tile := int(path[0])
    var value := int(entries[tile])
    var blank := entries.find(0)
    return {"kind": "reveal", "cells": [tile], "value": value, "to": blank, "area": [tile],
        "text": _t("Slide the %d next. It is the first move on the shortest way home. Tap Hint again to see it.") % value,
        "reveal_text": _t("The %d slid into the empty space. Undo takes it back.") % value}

## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Board positions of the tiles to slide, in order, from `start` to `goal`.
## Empty when `goal` cannot be reached.
static func solve(start: Array, goal: Array) -> Array:
    # On an odd-width board, two arrangements connect exactly when their tile
    # sequences (blank ignored) have the same inversion parity.
    if _inversions(start) % 2 != _inversions(goal) % 2:
        return []
    var goal_pos := _goal_positions(goal)
    # Work on one private copy; the search restores it as it backtracks.
    var board := start.duplicate()
    var manhattan := _manhattan(board, goal_pos)
    var bound := manhattan + 2 * _conflicts(board, goal_pos)
    while bound < SEARCH_LIMIT:
        var path: Array = []
        var next := _search(board, goal_pos, 0, manhattan, bound, -1, path)
        if next == FOUND:
            return path
        if next >= UNREACHED:
            break
        bound = next
    return []


## Depth-first search within `bound`. `manhattan` is the summed tile distance
## for `board`, updated by one tile per slide. Returns FOUND (path filled in), or
## the smallest estimate that exceeded the bound. `board` is restored on return
## unless the goal was found.
static func _search(board: Array, goal_pos: Array, g: int, manhattan: int, bound: int, came_from: int, path: Array) -> int:
    var h := manhattan + 2 * _conflicts(board, goal_pos)
    if g + h > bound:
        return g + h
    if h == 0:
        return FOUND
    var blank := board.find(0)
    var least := UNREACHED
    for direction in range(4):
        var tile_pos := _step(blank, direction)
        # Sliding the same tile straight back would only repeat the previous state.
        if tile_pos < 0 or tile_pos == came_from:
            continue
        var tile := int(board[tile_pos])
        var goal := int(goal_pos[tile])
        var delta := _distance(blank, goal) - _distance(tile_pos, goal)
        board[blank] = tile
        board[tile_pos] = 0
        path.append(tile_pos)
        var result := _search(board, goal_pos, g + 1, manhattan + delta, bound, blank, path)
        if result == FOUND:
            return FOUND
        path.pop_back()
        board[tile_pos] = tile
        board[blank] = 0
        least = mini(least, result)
    return least


static func _manhattan(board: Array, goal_pos: Array) -> int:
    var total := 0
    for i in range(board.size()):
        var tile := int(board[i])
        if tile != 0:
            total += _distance(i, int(goal_pos[tile]))
    return total


static func _distance(a: int, b: int) -> int:
    return absi(_row(a) - _row(b)) + absi(_col(a) - _col(b))


## Tiles that sit in their goal row (or goal column) in reversed order. Each
## line costs at least one tile removal per conflict cluster, and two per
## full reversal; see _line_removals.
static func _conflicts(board: Array, goal_pos: Array) -> int:
    var removed := 0
    for line in range(3):
        removed += _line_removals(
            _in_line(board, goal_pos, line * 3, line, true),
            _in_line(board, goal_pos, line * 3 + 1, line, true),
            _in_line(board, goal_pos, line * 3 + 2, line, true))
        removed += _line_removals(
            _in_line(board, goal_pos, line, line, false),
            _in_line(board, goal_pos, line + 3, line, false),
            _in_line(board, goal_pos, line + 6, line, false))
    return removed


## Goal offset (column for a row, row for a column) of the tile at `pos` when that
## tile belongs in this line, else -1. Blank and tiles that belong elsewhere give -1.
static func _in_line(board: Array, goal_pos: Array, pos: int, line: int, horizontal: bool) -> int:
    var tile := int(board[pos])
    if tile == 0:
        return -1
    var goal := int(goal_pos[tile])
    if horizontal:
        return _col(goal) if _row(goal) == line else -1
    return _row(goal) if _col(goal) == line else -1


## Fewest tile removals that clear the reversals among up to three tiles in one
## line (-1 marks an absent tile). Reversed pairs form a graph on at most three
## vertices: none, one or two edges need one removal, three edges need two.
static func _line_removals(a: int, b: int, c: int) -> int:
    var inversions := 0
    if a >= 0 and b >= 0 and a > b:
        inversions += 1
    if a >= 0 and c >= 0 and a > c:
        inversions += 1
    if b >= 0 and c >= 0 and b > c:
        inversions += 1
    if inversions == 0:
        return 0
    return 2 if inversions == 3 else 1


static func _goal_positions(goal: Array) -> Array:
    var out: Array = []
    out.resize(goal.size())
    for i in range(goal.size()):
        out[int(goal[i])] = i
    return out


static func _inversions(board: Array) -> int:
    var count := 0
    for i in range(board.size()):
        for j in range(i + 1, board.size()):
            var a := int(board[i])
            var b := int(board[j])
            if a != 0 and b != 0 and a > b:
                count += 1
    return count


## Position reached by moving one step in direction 0 up, 1 down, 2 left, 3 right;
## -1 when that step leaves the board.
static func _step(p: int, direction: int) -> int:
    match direction:
        0:
            return p - 3 if _row(p) > 0 else -1
        1:
            return p + 3 if _row(p) < 2 else -1
        2:
            return p - 1 if _col(p) > 0 else -1
        _:
            return p + 1 if _col(p) < 2 else -1


@warning_ignore("integer_division")
static func _row(p: int) -> int:
    return p / 3


static func _col(p: int) -> int:
    return p % 3
