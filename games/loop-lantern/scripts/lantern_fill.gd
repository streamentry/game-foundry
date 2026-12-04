extends RefCounted
## Finds the squares enclosed by a drawn loop with ray parity. From each square
## a ray runs left along its row; every drawn left side it crosses flips the
## inside/outside state. An odd count means the square lies inside the loop.

const Rules = preload("res://scripts/rules.gd")

## Sorted cell indices inside the loop described by `entries` (one 0/1 value per
## edge in Rules.edge_vertices order). Returns [] for an invalid level or blank entries.
static func inside_cells(level: Dictionary, entries: Array) -> Array:
    var inside: Array = []
    var n: int = Rules.size_of(level)
    if n == 0 or not Rules.valid_entries(level, entries):
        return inside
    for row in range(n):
        var crossings: int = 0
        for col in range(n):
            var cell: int = row * n + col
            # The left side of this square is crossed by the ray before the
            # square itself is tested, so count it first.
            crossings += int(entries[Rules.cell_edges(level, cell)[3]])
            if crossings % 2 == 1:
                inside.append(cell)
    inside.sort()
    return inside
