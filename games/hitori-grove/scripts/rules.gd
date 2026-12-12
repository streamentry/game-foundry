extends RefCounted
## Hitori: unshaded numbers must be unique within rows and columns,
## shaded cells never share an edge, all unshaded cells form one component.
## Boards are square, 4x4 through 7x7; the side is read from the level or
## from the entry count. Mark 2 is optional note "keep"; it counts as
## unshaded, not victory.

const MIN_SIDE: int = 4
const MAX_SIDE: int = 7

static func side_of(count: int) -> int:
    return int(round(sqrt(float(count))))

static func blank(level: Dictionary) -> Array:
    var n: int = int(level.get("size", MIN_SIDE))
    var out: Array = []
    out.resize(n * n)
    out.fill(0)
    return out

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var n: int = int(level.get("size", -1))
    if n < MIN_SIDE or n > MAX_SIDE:
        return false
    if typeof(raw) != TYPE_ARRAY or raw.size() != n * n:
        return false
    for value in raw:
        if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
            return false
        var number: float = float(value)
        if not is_finite(number) or floorf(number) != number or number < 0.0 or number > 2.0:
            return false
    return true

static func valid_level(level: Dictionary) -> bool:
    var n: int = int(level.get("size", -1))
    if n < MIN_SIDE or n > MAX_SIDE or typeof(level.get("numbers")) != TYPE_ARRAY or level["numbers"].size() != n * n:
        return false
    for digit in level["numbers"]:
        if int(digit) < 1 or int(digit) > n:
            return false
    return true

static func _neighbors(index: int, n: int) -> Array:
    var row: int = int(index / n)
    var col: int = index % n
    var out: Array = []
    for vector in [[-1,0],[1,0],[0,-1],[0,1]]:
        var rr: int = row + int(vector[0])
        var cc: int = col + int(vector[1])
        if rr >= 0 and rr < n and cc >= 0 and cc < n:
            out.append(rr * n + cc)
    return out

static func no_adjacent_shades(entries: Array) -> bool:
    var n: int = side_of(entries.size())
    for i in range(entries.size()):
        if int(entries[i]) != 1:
            continue
        for neighbor in _neighbors(i, n):
            if int(entries[neighbor]) == 1:
                return false
    return true

static func no_repeated_whites(level: Dictionary, entries: Array) -> bool:
    var n: int = int(level["size"])
    for row in range(n):
        var row_seen: Dictionary = {}
        var col_seen: Dictionary = {}
        for col in range(n):
            var a: int = row * n + col
            var b: int = col * n + row
            if int(entries[a]) != 1:
                var value: int = int(level["numbers"][a])
                if row_seen.has(value):
                    return false
                row_seen[value] = true
            if int(entries[b]) != 1:
                var value: int = int(level["numbers"][b])
                if col_seen.has(value):
                    return false
                col_seen[value] = true
    return true

static func whites_connected(entries: Array) -> bool:
    var n: int = side_of(entries.size())
    var whites: int = 0
    var start: int = -1
    for i in range(entries.size()):
        if int(entries[i]) != 1:
            whites += 1
            if start < 0:
                start = i
    if whites == 0:
        return false
    var visited: Dictionary = {}
    var stack: Array = [start]
    while not stack.is_empty():
        var here: int = stack.pop_back()
        if visited.has(here):
            continue
        visited[here] = true
        for neighbor in _neighbors(here, n):
            if int(entries[neighbor]) != 1 and not visited.has(neighbor):
                stack.append(neighbor)
    return visited.size() == whites

static func complete(level: Dictionary, entries: Array) -> bool:
    return valid_entries(level, entries) and no_adjacent_shades(entries) and \
        no_repeated_whites(level, entries) and whites_connected(entries)

static func status(level: Dictionary, entries: Array) -> String:
    if complete(level, entries):
        return str(TranslationServer.translate("Every white row and column is unique; the white area connects."))
    if not no_adjacent_shades(entries):
        return str(TranslationServer.translate("Two shaded squares share a side. Remove one."))
    if not whites_connected(entries):
        return str(TranslationServer.translate("The remaining white squares must stay connected."))
    # Neutral: nothing to report. The rules stay in the headline paragraph; the progress line counts shaded squares.
    return ""

# Exhaustive row-major search over shade sets (0 = white, 1 = shaded). A cell
# is shaded only if its upper and left neighbours are unshaded; a white cell
# only if no earlier white in its row or column has the same number. Both
# checks read decided cells only, so pruning is exact. Connectivity is checked
# on complete sets. Stops once `limit` answers are found.
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var n: int = int(level["size"])
    var marks: Array = blank(level)
    var found: Array = [0]
    _search(level, marks, 0, limit, found)
    return found[0]

static func _search(level: Dictionary, marks: Array, index: int, limit: int, found: Array) -> void:
    if found[0] >= limit:
        return
    var n: int = int(level["size"])
    var total: int = n * n
    if index == total:
        if whites_connected(marks):
            found[0] += 1
        return
    var row: int = int(index / n)
    var col: int = index % n
    var can_shade: bool = not (col > 0 and int(marks[index - 1]) == 1) and not (row > 0 and int(marks[index - n]) == 1)
    if can_shade:
        marks[index] = 1
        _search(level, marks, index + 1, limit, found)
        marks[index] = 0
    var value: int = int(level["numbers"][index])
    var clash: bool = false
    for cc in range(col):
        if int(marks[row * n + cc]) == 0 and int(level["numbers"][row * n + cc]) == value:
            clash = true
    for rr in range(row):
        if int(marks[rr * n + col]) == 0 and int(level["numbers"][rr * n + col]) == value:
            clash = true
    if not clash:
        _search(level, marks, index + 1, limit, found)

## Sorted indices of the squares in the same row or column as `index` that hold the
## same number, excluding `index` itself. An out-of-range index gives [].
static func peers(level: Dictionary, index: int) -> Array:
    var n: int = int(level.get("size", -1))
    if n < MIN_SIDE or n > MAX_SIDE or typeof(level.get("numbers")) != TYPE_ARRAY:
        return []
    var total: int = n * n
    if index < 0 or index >= total or level["numbers"].size() != total:
        return []
    var value: int = int(level["numbers"][index])
    var row: int = int(index / n)
    var col: int = index % n
    var out: Array = []
    # Row-major scan yields ascending indices, so the result is already sorted.
    for other in range(total):
        if other == index or int(level["numbers"][other]) != value:
            continue
        if int(other / n) == row or other % n == col:
            out.append(other)
    return out

## A row or column is settled when no number appears more than once among its squares
## that are not shaded (entry 1). Keep marks and plain squares both count as unshaded.
## This says only "no repeats left"; it does not say the line is correct. Invalid level
## or entries give empty arrays, so no tick shows.
static func settled_lines(level: Dictionary, entries: Array) -> Dictionary:
    if not valid_level(level) or not valid_entries(level, entries):
        return {"rows": [], "cols": []}
    var n: int = int(level["size"])
    var rows: Array = []
    var cols: Array = []
    for line in range(n):
        rows.append(_unshaded_unique(level, entries, line * n, 1, n))
        cols.append(_unshaded_unique(level, entries, line, n, n))
    return {"rows": rows, "cols": cols}

## Walks n squares from `start` in `step` increments and reports whether the unshaded
## numbers among them are all different.
static func _unshaded_unique(level: Dictionary, entries: Array, start: int, step: int, n: int) -> bool:
    var seen: Dictionary = {}
    for k in range(n):
        var at: int = start + k * step
        if int(entries[at]) == 1:
            continue
        var value: int = int(level["numbers"][at])
        if seen.has(value):
            return false
        seen[value] = true
    return true
