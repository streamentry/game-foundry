extends RefCounted
## 0 unknown; 1 sea; 2 island. A numbered clue fixes an island cell.
## Boards are square, from MIN_SIDE to MAX_SIDE. Every land component has one
## clue and exactly its stated area. Sea is one connected component, with no
## all-sea 2x2 block.

const MIN_SIDE: int = 4
const MAX_SIDE: int = 7
const MAX_CLUES: int = 12
const MAX_CLUE_NUMBER: int = 9

static func side_of(count: int) -> int:
    return int(round(sqrt(float(count))))

static func clues_by_cell(level: Dictionary) -> Dictionary:
    var known: Dictionary = {}
    for clue in level["clues"]:
        known[int(clue[0])] = int(clue[1])
    return known

static func blank(level: Dictionary) -> Array:
    var side: int = int(level.get("size", 4))
    var out: Array = []
    out.resize(side * side)
    out.fill(0)
    for clue in level["clues"]:
        out[int(clue[0])] = 2
    return out

static func valid_level(level: Dictionary) -> bool:
    var side: int = int(level.get("size", 0))
    if side < MIN_SIDE or side > MAX_SIDE or typeof(level.get("clues", null)) != TYPE_ARRAY:
        return false
    var cells: int = side * side
    var seen: Dictionary = {}
    var area: int = 0
    if level["clues"].size() < 2 or level["clues"].size() > MAX_CLUES:
        return false
    for clue in level["clues"]:
        if typeof(clue) != TYPE_ARRAY or clue.size() != 2:
            return false
        var id: int = int(clue[0])
        var number: int = int(clue[1])
        if id < 0 or id >= cells or number < 1 or number > MAX_CLUE_NUMBER or seen.has(id):
            return false
        seen[id] = true
        area += number
    return area < cells and area >= 2

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var side: int = int(level.get("size", 0))
    if side < MIN_SIDE or side > MAX_SIDE:
        return false
    if typeof(raw) != TYPE_ARRAY or raw.size() != side * side:
        return false
    for value in raw:
        if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
            return false
        var v: float = float(value)
        if not is_finite(v) or floorf(v) != v or v < 0.0 or v > 2.0:
            return false
    for id in clues_by_cell(level):
        if int(raw[id]) != 2:
            return false
    return true

static func neighbors(index: int, side: int = 4) -> Array:
    var result: Array = []
    if index >= side:
        result.append(index - side)
    if index < side * (side - 1):
        result.append(index + side)
    if index % side > 0:
        result.append(index - 1)
    if index % side < side - 1:
        result.append(index + 1)
    return result

static func _component(entries: Array, origin: int, target: int, seen: Dictionary) -> Array:
    var side: int = side_of(entries.size())
    var result: Array = []
    var pending: Array = [origin]
    seen[origin] = true
    while not pending.is_empty():
        var here: int = pending.pop_back()
        result.append(here)
        for nearby in neighbors(here, side):
            if int(entries[nearby]) == target and not seen.has(nearby):
                seen[nearby] = true
                pending.append(nearby)
    return result

static func _all_sea_block(entries: Array) -> bool:
    var side: int = side_of(entries.size())
    for row in range(side - 1):
        for col in range(side - 1):
            var i: int = row * side + col
            if int(entries[i]) == 1 and int(entries[i + 1]) == 1 and \
                    int(entries[i + side]) == 1 and int(entries[i + side + 1]) == 1:
                return true
    return false

static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries) or _all_sea_block(entries):
        return false
    for v in entries:
        if int(v) == 0:
            return false
    var cells: int = entries.size()
    var seen_sea: Dictionary = {}
    var sea_count: int = 0
    var start: int = -1
    for i in range(cells):
        if int(entries[i]) == 1:
            sea_count += 1
            if start < 0:
                start = i
    if start < 0:
        return false
    if _component(entries, start, 1, seen_sea).size() != sea_count:
        return false
    var known: Dictionary = clues_by_cell(level)
    var seen_land: Dictionary = {}
    var found: int = 0
    for id in range(cells):
        if int(entries[id]) != 2 or seen_land.has(id):
            continue
        var island: Array = _component(entries, id, 2, seen_land)
        var clues_here: int = 0
        var target: int = -1
        for cell in island:
            if known.has(cell):
                clues_here += 1
                target = int(known[cell])
        if clues_here != 1 or island.size() != target:
            return false
        found += 1
    return found == known.size()

const STATUS_TEXT := {
    "solved": "One connected sea, correctly sized islands. The bay is complete.",
    "block": "A 2×2 sea square is not allowed.",
    "touching": "Two numbered islands are touching. Keep them separate.",
    "too_big": "An island has more cells than its number.",
    # Neutral: nothing to report. The rules stay in the headline paragraph; the progress line counts decided squares.
    "open": "",
}

## Shown text for a status code, translated through the string table.
static func status_text(code: String) -> String:
    return str(TranslationServer.translate(STATUS_TEXT.get(code, STATUS_TEXT["open"])))

static func status(level: Dictionary, entries: Array) -> String:
    return status_text(status_code(level, entries))

## Language-free status: "solved", "block", "touching", "too_big" or "open".
static func status_code(level: Dictionary, entries: Array) -> String:
    if complete(level, entries):
        return "solved"
    if _all_sea_block(entries):
        return "block"
    var known: Dictionary = clues_by_cell(level)
    var seen: Dictionary = {}
    for id in range(entries.size()):
        if int(entries[id]) != 2 or seen.has(id):
            continue
        var land: Array = _component(entries, id, 2, seen)
        var clues_here: int = 0
        var size_limit: int = entries.size()
        for cell in land:
            if known.has(cell):
                clues_here += 1
                size_limit = int(known[cell])
        if clues_here > 1:
            return "touching"
        if land.size() > size_limit:
            return "too_big"
    return "open"

## Cells of the conflict that status_code reports, sorted. Checks run in the same
## order: the first all-sea 2x2 block (row-major), else the first land group, in
## cell-id order, that holds more than one clue or is bigger than its clue number.
## Returns [] when the status is "solved" or "open".
static func conflict_cells(level: Dictionary, entries: Array) -> Array:
    var code: String = status_code(level, entries)
    if code == "solved" or code == "open":
        return []
    var side: int = side_of(entries.size())
    if code == "block":
        for row in range(side - 1):
            for col in range(side - 1):
                var i: int = row * side + col
                if int(entries[i]) == 1 and int(entries[i + 1]) == 1 and \
                        int(entries[i + side]) == 1 and int(entries[i + side + 1]) == 1:
                    return [i, i + 1, i + side, i + side + 1]
        return []
    var known: Dictionary = clues_by_cell(level)
    var seen: Dictionary = {}
    for id in range(entries.size()):
        if int(entries[id]) != 2 or seen.has(id):
            continue
        var land: Array = _component(entries, id, 2, seen)
        var clues_here: int = 0
        var size_limit: int = entries.size()
        for cell in land:
            if known.has(cell):
                clues_here += 1
                size_limit = int(known[cell])
        if clues_here > 1 or land.size() > size_limit:
            land.sort()
            return land
    return []

## Exact solution counter: row-major backtracking with pruning. Each pruning
## rule only discards partial boards that can never be completed, so the count
## is exact up to `limit`. Every complete candidate is checked by complete().
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var side: int = int(level["size"])
    var cells: int = side * side
    var known: Dictionary = clues_by_cell(level)
    var area: int = 0
    for clue in level["clues"]:
        area += int(clue[1])
    var val: Array = []
    val.resize(cells)
    val.fill(0)
    for id in known:
        val[id] = 2
    var ctx: Dictionary = {"level": level, "val": val, "side": side, "known": known,
        "area": area, "sea_total": cells - area, "limit": limit, "found": 0}
    _search(ctx, 0, known.size(), 0)
    return int(ctx["found"])

static func _search(ctx: Dictionary, start: int, land_count: int, sea_count: int) -> void:
    if int(ctx["found"]) >= int(ctx["limit"]):
        return
    var val: Array = ctx["val"]
    var i: int = start
    while i < val.size() and int(val[i]) != 0:
        i += 1
    if i == val.size():
        if complete(ctx["level"], val):
            ctx["found"] = int(ctx["found"]) + 1
        return
    for value in [2, 1]:
        if value == 2 and land_count + 1 > int(ctx["area"]):
            continue
        if value == 1 and sea_count + 1 > int(ctx["sea_total"]):
            continue
        val[i] = value
        var sea_next: int = sea_count + (1 if value == 1 else 0)
        var land_next: int = land_count + (1 if value == 2 else 0)
        if _consistent(ctx, i, value, sea_next):
            _search(ctx, i + 1, land_next, sea_next)
        val[i] = 0
        if int(ctx["found"]) >= int(ctx["limit"]):
            return

static func _flood(val: Array, side: int, start: int, ok: Array) -> Array:
    var seen: Dictionary = {start: true}
    var pending: Array = [start]
    var result: Array = []
    while not pending.is_empty():
        var here: int = pending.pop_back()
        result.append(here)
        for nearby in neighbors(here, side):
            if not seen.has(nearby) and ok.has(int(val[nearby])):
                seen[nearby] = true
                pending.append(nearby)
    return result

static func _sea_block_at(val: Array, side: int, i: int) -> bool:
    var r: int = i / side
    var c: int = i % side
    for r0 in [r - 1, r]:
        for c0 in [c - 1, c]:
            if r0 >= 0 and c0 >= 0 and r0 < side - 1 and c0 < side - 1:
                var a: int = r0 * side + c0
                if int(val[a]) == 1 and int(val[a + 1]) == 1 and \
                        int(val[a + side]) == 1 and int(val[a + side + 1]) == 1:
                    return true
    return false

static func _consistent(ctx: Dictionary, i: int, value: int, sea_count: int) -> bool:
    var val: Array = ctx["val"]
    var side: int = int(ctx["side"])
    var known: Dictionary = ctx["known"]
    if value == 1:
        if _sea_block_at(val, side, i):
            return false
        # Sea that is cut off from the rest of the sea can never reconnect.
        var sea_seen: int = 0
        for cell in _flood(val, side, i, [0, 1]):
            if int(val[cell]) == 1:
                sea_seen += 1
        if sea_seen != sea_count:
            return false
        # A numbered island needs enough cells that are not sea to reach its size.
        for clue_cell in known:
            if _flood(val, side, clue_cell, [0, 2]).size() < int(known[clue_cell]):
                return false
        return true
    var comp: Array = _flood(val, side, i, [2])
    var clue_hits: int = 0
    var number: int = 0
    var closed: bool = true
    for cell in comp:
        if known.has(cell):
            clue_hits += 1
            number = int(known[cell])
        for nearby in neighbors(cell, side):
            if int(val[nearby]) == 0:
                closed = false
    if clue_hits > 1:
        return false
    if clue_hits == 1 and comp.size() > number:
        return false
    if closed and (clue_hits != 1 or comp.size() != number):
        return false
    return true

## Read-only feedback helper (does not change any rule): clue cell id -> sorted cells
## of each island whose land component holds exactly one clue and has that clue's size.
static func sized_islands(level: Dictionary, entries: Array) -> Dictionary:
    var result: Dictionary = {}
    if not valid_entries(level, entries):
        return result
    var known: Dictionary = clues_by_cell(level)
    var seen: Dictionary = {}
    for id in range(entries.size()):
        if int(entries[id]) != 2 or seen.has(id):
            continue
        var island: Array = _component(entries, id, 2, seen)
        var clue_cells: Array = []
        for cell in island:
            if known.has(cell):
                clue_cells.append(cell)
        if clue_cells.size() == 1 and island.size() == int(known[clue_cells[0]]):
            island.sort()
            result[clue_cells[0]] = island
    return result
