extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

func _stars_at(level: Dictionary, cells: Array) -> Array:
    var entries: Array = Rules.blank(level)
    for index in cells:
        entries[int(index)] = 1
    return entries


## First two cells (ascending) that share a region but not a row or column, and do not touch.
func _find_region_pair(level: Dictionary) -> Array:
    var n: int = int(level["size"])
    for a in range(n * n):
        for b in range(a + 1, n * n):
            if int(a / n) == int(b / n) or a % n == b % n:
                continue
            if int(level["regions"][a]) == int(level["regions"][b]) and not Rules.touching(a, b, n):
                return [a, b]
    return []


## First two cells (ascending) that touch diagonally in different regions.
func _find_touch_pair(level: Dictionary) -> Array:
    var n: int = int(level["size"])
    for a in range(n * n):
        for b in range(a + 1, n * n):
            if int(a / n) == int(b / n) or a % n == b % n:
                continue
            if Rules.touching(a, b, n) and int(level["regions"][a]) != int(level["regions"][b]):
                return [a, b]
    return []


func _check_clashes(level: Dictionary) -> void:
    var n: int = int(level["size"])
    expect(Rules.first_clash(level, Rules.blank(level)).is_empty(), "empty board has no clash")

    var row_pair: Array = [n, 2 * n - 1]   # row 2, columns 1 and n
    var row_entries: Array = _stars_at(level, row_pair)
    var row_clash: Dictionary = Rules.first_clash(level, row_entries)
    expect(row_clash.get("kind", "") == "row" and row_clash.get("cells", []) == row_pair,
        "same row gives row clash on exactly those cells")
    expect(Rules.status(level, row_entries).contains("Two stars share row 2."),
        "row clash status names row 2")

    var column_pair: Array = [0, (n - 1) * n]   # column 1, rows 1 and n
    var column_clash: Dictionary = Rules.first_clash(level, _stars_at(level, column_pair))
    expect(column_clash.get("kind", "") == "column" and column_clash.get("cells", []) == column_pair,
        "same column gives column clash on exactly those cells")
    expect(Rules.status(level, _stars_at(level, column_pair)).contains("Two stars share column 1."),
        "column clash status names column 1")

    var region_pair: Array = _find_region_pair(level)
    expect(region_pair.size() == 2, "fixture has a region-only pair")
    if region_pair.size() == 2:
        var region_clash: Dictionary = Rules.first_clash(level, _stars_at(level, region_pair))
        expect(region_clash.get("kind", "") == "region" and region_clash.get("cells", []) == region_pair,
            "same region gives region clash on exactly those cells")
        var letter: String = str(char(65 + int(level["regions"][region_pair[0]])))
        expect(Rules.status(level, _stars_at(level, region_pair)).contains("Two stars share region %s." % letter),
            "region clash status names the region letter")

    var touch_pair: Array = _find_touch_pair(level)
    expect(touch_pair.size() == 2, "fixture has a diagonal touching pair")
    if touch_pair.size() == 2:
        var touch_clash: Dictionary = Rules.first_clash(level, _stars_at(level, touch_pair))
        expect(touch_clash.get("kind", "") == "touch" and touch_clash.get("cells", []) == touch_pair,
            "diagonal neighbours give touch clash on exactly those cells")
        expect(Rules.status(level, _stars_at(level, touch_pair)).contains("Two stars touch (row"),
            "touch clash status describes the touch")

    var partial: Array = Factory.reference_stars(0).slice(0, 2)
    expect(Rules.first_clash(level, _stars_at(level, partial)).is_empty(),
        "valid partial board has no clash")
    expect(not Rules.status(level, _stars_at(level, partial)).contains("Two stars"),
        "valid partial board shows no clash status")


func _initialize() -> void:
    var seen: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(Rules.valid_level(board), "board %d has five connected regions" % index)
        expect(Rules.count_solutions(board, 2) == 1, "board %d has one star placement" % index)
        var stars: Array = Factory.reference_stars(index)
        var entries: Array = Rules.blank(board)
        for id in stars:
            entries[int(id)] = 1
        expect(Rules.complete(board, entries), "board %d reference solution" % index)
        expect(Rules.valid_entries(board, entries), "board %d entries can be saved" % index)
        var key: String = str(board["regions"])
        expect(not seen.has(key), "board %d has a distinct placement of regions" % index)
        seen[key] = true
    var first: Dictionary = Factory.make(0)
    var altered: Array = Rules.blank(first)
    altered[0] = 1
    altered[1] = 1
    expect(not Rules.complete(first, altered), "adjacent stars rejected")
    expect(not Rules.valid_entries(first, [2, 1]), "invalid save length")
    expect(Rules.touching(0, 6, 5) and not Rules.touching(0, 14, 5),
        "diagonal contact and distant independence")
    _check_clashes(first)
    print("Star Atlas rules: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
