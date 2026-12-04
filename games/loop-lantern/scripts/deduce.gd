extends RefCounted
## Pure deduction solver for Loop Lantern. Starting from all edges UNKNOWN, it
## applies sound local rules until none changes anything. Each decision is kept
## as a step with the rule that justified it, so hints can explain the reasoning.

const Rules = preload("res://scripts/rules.gd")

const UNKNOWN: int = -1
const OFF: int = 0
const ON: int = 1
const MAX_PASSES: int = 10000

## Returns {"edges": final states, "steps": [{"edge", "value", "rule"}], "solved": bool}.
## "solved" is true only when no edge is left UNKNOWN.
static func solve(level: Dictionary) -> Dictionary:
    var ctx: Dictionary = _context(level)
    var passes: int = 0
    while passes < MAX_PASSES:
        passes += 1
        if not _pass(ctx) and not _probe_pass(ctx):
            break
    var edges: Array = ctx["edges"]
    return {
        "edges": edges,
        "steps": ctx["steps"],
        "solved": not edges.is_empty() and not edges.has(UNKNOWN),
    }

## True when every decided edge (ON or OFF) matches the solution's membership.
static func agrees(level: Dictionary, edges: Array, solution: Array) -> bool:
    if edges.size() != Rules.edge_vertices(level).size():
        return false
    var on_solution: Dictionary = {}
    for id in solution:
        on_solution[int(id)] = true
    for e in range(edges.size()):
        if int(edges[e]) == UNKNOWN:
            continue
        if (int(edges[e]) == ON) != on_solution.has(e):
            return false
    return true

## Precomputes the adjacency once so each pass only reads arrays.
static func _context(level: Dictionary) -> Dictionary:
    var graph: Array = Rules.edge_vertices(level)
    var incident: Array = []
    for v in range(Rules.vertex_count(level)):
        incident.append([])
    for e in range(graph.size()):
        for v in graph[e]:
            incident[int(v)].append(e)
    var cells: Array = []
    for cell in range(Rules.cell_count(level)):
        cells.append(Rules.cell_edges(level, cell))
    var edges: Array = []
    edges.resize(graph.size())
    edges.fill(UNKNOWN)
    return {
        "level": level, "graph": graph, "incident": incident,
        "cells": cells, "edges": edges, "steps": [],
    }

static func _pass(ctx: Dictionary) -> bool:
    var changed: bool = _clue_pass(ctx)
    changed = _corner_pass(ctx) or changed
    return _loop_pass(ctx) or changed

## Failed-literal probe, used only when the rules above stall. An unknown side
## whose ON (or OFF) assumption leads to a contradiction is decided the other way.
## Sound: any solution containing the assumed value would have to survive the
## same sound propagation, so a contradiction proves the assumption false.
static func _probe_pass(ctx: Dictionary) -> bool:
    var edges: Array = ctx["edges"]
    var changed: bool = false
    for e in range(edges.size()):
        if edges[e] != UNKNOWN:
            continue
        var on_ok: bool = _survives(ctx, e, ON)
        var off_ok: bool = _survives(ctx, e, OFF)
        if on_ok and not off_ok:
            changed = _decide(ctx, e, ON, "probe") or changed
        elif off_ok and not on_ok:
            changed = _decide(ctx, e, OFF, "probe") or changed
    return changed

## Assumes one side on a copy of the state, propagates the rules, and reports
## whether the assumption survives without a contradiction.
static func _survives(ctx: Dictionary, e: int, value: int) -> bool:
    var trial: Dictionary = ctx.duplicate()
    trial["edges"] = ctx["edges"].duplicate()
    trial["steps"] = []
    trial["edges"][e] = value
    var passes: int = 0
    while passes < MAX_PASSES and _pass(trial):
        passes += 1
    return not _contradicts(trial)

## A clue exceeded or unreachable, a corner with three sides, or a closed loop
## that shares the drawing with another drawn side.
static func _contradicts(ctx: Dictionary) -> bool:
    var clues: Array = ctx["level"]["clues"]
    var edges: Array = ctx["edges"]
    for cell in range(clues.size()):
        var clue: int = int(clues[cell])
        if clue < 0:
            continue
        var on: int = 0
        var unknown: int = 0
        for e in ctx["cells"][cell]:
            if edges[e] == ON:
                on += 1
            elif edges[e] == UNKNOWN:
                unknown += 1
        if on > clue or on + unknown < clue:
            return true
    for vertex in range(ctx["incident"].size()):
        var on: int = 0
        for e in ctx["incident"][vertex]:
            if edges[e] == ON:
                on += 1
        if on > 2:
            return true
    return _closed_clash(ctx)

## The component of the first drawn side. If every corner in it has degree two
## it is a closed loop, which must then contain every drawn side.
static func _closed_clash(ctx: Dictionary) -> bool:
    var graph: Array = ctx["graph"]
    var edges: Array = ctx["edges"]
    var first: int = edges.find(ON)
    if first < 0:
        return false
    var total: int = edges.count(ON)
    var reached: Dictionary = {}
    var stack: Array = [int(graph[first][0])]
    var closed: bool = true
    var degree_sum: int = 0
    while not stack.is_empty():
        var here: int = int(stack.pop_back())
        if reached.has(here):
            continue
        reached[here] = true
        var degree: int = 0
        for e in ctx["incident"][here]:
            if edges[e] != ON:
                continue
            degree += 1
            var ends: Array = graph[e]
            stack.append(int(ends[1]) if int(ends[0]) == here else int(ends[0]))
        if degree != 2:
            closed = false
        degree_sum += degree
    return closed and degree_sum / 2 < total

## Records a decision only when the edge is still UNKNOWN.
static func _decide(ctx: Dictionary, edge: int, value: int, rule: String) -> bool:
    var edges: Array = ctx["edges"]
    if edges[edge] != UNKNOWN:
        return false
    edges[edge] = value
    ctx["steps"].append({"edge": edge, "value": value, "rule": rule})
    return true

## clue_full and clue_need: a clue fixes its unknown sides when the count is met
## or when the remaining unknowns are exactly the sides still needed.
static func _clue_pass(ctx: Dictionary) -> bool:
    var clues: Array = ctx["level"]["clues"]
    var edges: Array = ctx["edges"]
    var changed: bool = false
    for cell in range(clues.size()):
        var clue: int = int(clues[cell])
        if clue < 0:
            continue
        var on: int = 0
        var unknown: Array = []
        for e in ctx["cells"][cell]:
            if edges[e] == ON:
                on += 1
            elif edges[e] == UNKNOWN:
                unknown.append(e)
        if unknown.is_empty():
            continue
        if on == clue:
            for e in unknown:
                changed = _decide(ctx, e, OFF, "clue_full") or changed
        elif on + unknown.size() == clue:
            for e in unknown:
                changed = _decide(ctx, e, ON, "clue_need") or changed
    return changed

## corner_full, corner_extend and corner_dead: every used corner has degree two,
## so a corner with two sides drawn closes off and one with a single side must
## continue through its only unknown side.
static func _corner_pass(ctx: Dictionary) -> bool:
    var edges: Array = ctx["edges"]
    var changed: bool = false
    for vertex in range(ctx["incident"].size()):
        var on: int = 0
        var unknown: Array = []
        for e in ctx["incident"][vertex]:
            if edges[e] == ON:
                on += 1
            elif edges[e] == UNKNOWN:
                unknown.append(e)
        if unknown.is_empty():
            continue
        if on == 2:
            for e in unknown:
                changed = _decide(ctx, e, OFF, "corner_full") or changed
        elif on == 1 and unknown.size() == 1:
            changed = _decide(ctx, unknown[0], ON, "corner_extend") or changed
        elif on == 0 and unknown.size() == 1:
            changed = _decide(ctx, unknown[0], OFF, "corner_dead") or changed
    return changed

## no_early_loop: an unknown side joining two corners already linked by drawn
## sides would close a loop. That is only allowed when the closed loop would be
## the whole solution, so it is skipped in that case (see _closes_solution).
static func _loop_pass(ctx: Dictionary) -> bool:
    var edges: Array = ctx["edges"]
    var graph: Array = ctx["graph"]
    var changed: bool = false
    for e in range(edges.size()):
        if edges[e] != UNKNOWN:
            continue
        var ends: Array = graph[e]
        if not _connected(ctx, int(ends[0]), int(ends[1])):
            continue
        if _closes_solution(ctx, e):
            continue
        changed = _decide(ctx, e, OFF, "no_early_loop") or changed
    return changed

## Sound because a solution containing the drawn path plus this side would have
## its single loop equal to exactly that candidate. If the candidate is not a
## complete puzzle, no solution can contain the side, so it may be turned off.
static func _closes_solution(ctx: Dictionary, e: int) -> bool:
    var candidate: Array = ctx["edges"].duplicate()
    for i in range(candidate.size()):
        if candidate[i] != ON:
            candidate[i] = OFF
    candidate[e] = ON
    return Rules.complete(ctx["level"], candidate)

## Breadth search over drawn sides from start, looking for goal.
static func _connected(ctx: Dictionary, start: int, goal: int) -> bool:
    var graph: Array = ctx["graph"]
    var edges: Array = ctx["edges"]
    var reached: Dictionary = {start: true}
    var stack: Array = [start]
    while not stack.is_empty():
        var here: int = int(stack.pop_back())
        if here == goal:
            return true
        for e in ctx["incident"][here]:
            if edges[e] != ON:
                continue
            var ends: Array = graph[e]
            var other: int = int(ends[1]) if int(ends[0]) == here else int(ends[0])
            if not reached.has(other):
                reached[other] = true
                stack.append(other)
    return false
