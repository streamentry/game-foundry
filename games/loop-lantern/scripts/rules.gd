extends RefCounted
## Slitherlink on an N x N grid of squares (N = 3..7): each clue counts selected
## square sides, every used corner has degree exactly two, and all selected
## sides form ONE nonempty closed loop.

const MIN_SIZE: int = 3
const MAX_SIZE: int = 7

static func size_of(level: Dictionary) -> int:
    var n: int = int(level.get("size", 0))
    return n if n >= MIN_SIZE and n <= MAX_SIZE else 0

static func cell_count(level: Dictionary) -> int:
    var n: int = size_of(level)
    return n * n

static func vertex_count(level: Dictionary) -> int:
    var n: int = size_of(level)
    return (n + 1) * (n + 1)

## Edges are listed per corner in row-major order: the right side (when not on
## the last column), then the down side (when not on the last row).
static func edge_vertices(level: Dictionary) -> Array:
    var edges: Array = []
    var n: int = size_of(level)
    if n == 0:
        return edges
    for row in range(n + 1):
        for col in range(n + 1):
            var vertex: int = row * (n + 1) + col
            if col < n:
                edges.append([vertex, vertex + 1])
            if row < n:
                edges.append([vertex, vertex + n + 1])
    return edges

static func blank(level: Dictionary) -> Array:
    var entries: Array = []
    entries.resize(edge_vertices(level).size())
    entries.fill(0)
    return entries

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    if typeof(raw) != TYPE_ARRAY or raw.size() != edge_vertices(level).size():
        return false
    for value in raw:
        if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
            return false
        var num: float = float(value)
        if not is_finite(num) or floorf(num) != num or num < 0.0 or num > 1.0:
            return false
    return true

static func valid_level(level: Dictionary) -> bool:
    var cells: int = cell_count(level)
    if cells == 0 or typeof(level.get("clues")) != TYPE_ARRAY or level["clues"].size() != cells:
        return false
    for clue in level["clues"]:
        if int(clue) < -1 or int(clue) > 4:
            return false
    return true

static func _find_edge(level: Dictionary, a: int, b: int) -> int:
    var graph: Array = edge_vertices(level)
    for i in range(graph.size()):
        var edge: Array = graph[i]
        if (edge[0] == a and edge[1] == b) or (edge[0] == b and edge[1] == a):
            return i
    return -1

static func cell_edges(level: Dictionary, cell: int) -> Array:
    var n: int = size_of(level)
    if cell < 0 or cell >= n * n:
        return []
    var stride: int = n + 1
    var row: int = int(cell / n)
    var col: int = cell % n
    var v: int = row * stride + col
    # Top, right, bottom, left
    return [_find_edge(level, v, v + 1),
        _find_edge(level, v + 1, v + stride + 1),
        _find_edge(level, v + stride, v + stride + 1),
        _find_edge(level, v, v + stride)]

static func degree(entries: Array, vertex: int, graph: Array) -> int:
    var count: int = 0
    for i in range(entries.size()):
        if int(entries[i]) == 1 and graph[i].has(vertex):
            count += 1
    return count

static func clues_respected(level: Dictionary, entries: Array) -> bool:
    for cell in range(cell_count(level)):
        var clue: int = int(level["clues"][cell])
        if clue < 0:
            continue
        var marked: int = 0
        for edge in cell_edges(level, cell):
            marked += int(entries[edge])
        if marked != clue:
            return false
    return true

static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries) or not clues_respected(level, entries):
        return false
    var graph: Array = edge_vertices(level)
    var used: Array = []
    for i in range(entries.size()):
        if int(entries[i]) == 1:
            used.append(i)
    if used.size() < 4:
        return false
    for vertex in range(vertex_count(level)):
        var d: int = degree(entries, vertex, graph)
        if d != 0 and d != 2:
            return false
    # The first marked edge forms a connected component. Every other marked
    # edge must lie in that component, otherwise multiple loops were drawn.
    var reached: Dictionary = {}
    var stack: Array = [int(graph[used[0]][0])]
    while not stack.is_empty():
        var here: int = stack.pop_back()
        if reached.has(here):
            continue
        reached[here] = true
        for id in used:
            var edge: Array = graph[id]
            if int(edge[0]) == here and not reached.has(edge[1]):
                stack.append(edge[1])
            if int(edge[1]) == here and not reached.has(edge[0]):
                stack.append(edge[0])
    for id in used:
        if not reached.has(graph[id][0]) or not reached.has(graph[id][1]):
            return false
    return true

## Language-free state of the drawing: "solved", "too_many_sides", "branches" or "open".
## The status text and the conflict cue both follow from this code.
static func verdict(level: Dictionary, entries: Array) -> String:
    if complete(level, entries):
        return "solved"
    var graph: Array = edge_vertices(level)
    for cell in range(cell_count(level)):
        var clue: int = int(level["clues"][cell])
        if clue < 0:
            continue
        var count: int = 0
        for edge in cell_edges(level, cell):
            count += int(entries[edge])
        if count > clue:
            return "too_many_sides"
    for vertex in range(vertex_count(level)):
        if degree(entries, vertex, graph) > 2:
            return "branches"
    return "open"

## True when a clue or a corner already breaks the rules (the two conflict messages).
static func conflict(level: Dictionary, entries: Array) -> bool:
    var code: String = verdict(level, entries)
    return code == "too_many_sides" or code == "branches"

static func status(level: Dictionary, entries: Array) -> String:
    var code: String = verdict(level, entries)
    if code == "solved":
        return _t("One closed loop, every visible clue satisfied.")
    if code == "too_many_sides":
        return _t("A square has more sides than its clue allows.")
    if code == "branches":
        return _t("The line branches. A loop cannot branch.")
    # Nothing wrong: the rules are on screen and the count is on the progress line.
    return ""

static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))

## Counts loops that satisfy every visible clue, stopping at `limit`. Sides are
## decided in graph order; each square's count and each corner's degree prune
## the search, then a finished set must form one connected loop.
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var graph: Array = edge_vertices(level)
    var edge_total: int = graph.size()
    var cells: int = cell_count(level)
    var cells_of_edge: Array = []
    cells_of_edge.resize(edge_total)
    for e in range(edge_total):
        cells_of_edge[e] = []
    for cell in range(cells):
        for e in cell_edges(level, cell):
            cells_of_edge[int(e)].append(cell)
    var last_edge: Array = []
    last_edge.resize(vertex_count(level))
    last_edge.fill(-1)
    for e in range(edge_total):
        for v in graph[e]:
            last_edge[int(v)] = e
    var closing: Array = []
    closing.resize(edge_total)
    for e in range(edge_total):
        closing[e] = []
    for v in range(vertex_count(level)):
        if last_edge[v] >= 0:
            closing[last_edge[v]].append(v)
    var search: Dictionary = {
        "graph": graph, "edge_count": edge_total, "clues": level["clues"],
        "cells_of_edge": cells_of_edge, "closing": closing,
        "marked": _zeros(cells), "unknown": _fours(cells),
        "deg": _zeros(vertex_count(level)), "val": _zeros(edge_total),
    }
    var state: Dictionary = {"found": 0, "limit": limit}
    _search(search, state, 0)
    return int(state["found"])

static func _zeros(count: int) -> Array:
    var values: Array = []
    values.resize(count)
    values.fill(0)
    return values

static func _fours(count: int) -> Array:
    var values: Array = []
    values.resize(count)
    values.fill(4)
    return values

static func _search(s: Dictionary, state: Dictionary, e: int) -> void:
    if int(state["found"]) >= int(state["limit"]):
        return
    if e == int(s["edge_count"]):
        if _single_loop(s):
            state["found"] = int(state["found"]) + 1
        return
    var graph: Array = s["graph"]
    var a: int = int(graph[e][0])
    var b: int = int(graph[e][1])
    var touching: Array = s["cells_of_edge"][e]
    for x in [0, 1]:
        s["val"][e] = x
        for c in touching:
            s["unknown"][c] -= 1
            s["marked"][c] += x
        if x == 1:
            s["deg"][a] += 1
            s["deg"][b] += 1
        if _consistent(s, e, touching):
            _search(s, state, e + 1)
        if x == 1:
            s["deg"][a] -= 1
            s["deg"][b] -= 1
        for c in touching:
            s["unknown"][c] += 1
            s["marked"][c] -= x
        s["val"][e] = 0
        if int(state["found"]) >= int(state["limit"]):
            return

static func _consistent(s: Dictionary, e: int, touching: Array) -> bool:
    for c in touching:
        var clue: int = int(s["clues"][c])
        if clue >= 0 and (int(s["marked"][c]) > clue or int(s["marked"][c]) + int(s["unknown"][c]) < clue):
            return false
    var graph: Array = s["graph"]
    for v in graph[e]:
        if int(s["deg"][v]) > 2:
            return false
    for v in s["closing"][e]:
        var d: int = int(s["deg"][v])
        if d != 0 and d != 2:
            return false
    return true

static func _single_loop(s: Dictionary) -> bool:
    var graph: Array = s["graph"]
    var used: Array = []
    for i in range(int(s["edge_count"])):
        if int(s["val"][i]) == 1:
            used.append(i)
    if used.is_empty():
        return false
    var reached: Dictionary = {}
    var stack: Array = [int(graph[used[0]][0])]
    while not stack.is_empty():
        var here: int = stack.pop_back()
        if reached.has(here):
            continue
        reached[here] = true
        for id in used:
            var edge: Array = graph[id]
            if int(edge[0]) == here and not reached.has(edge[1]):
                stack.append(edge[1])
            if int(edge[1]) == here and not reached.has(edge[0]):
                stack.append(edge[0])
    for id in used:
        if not reached.has(graph[id][0]) or not reached.has(graph[id][1]):
            return false
    return true
