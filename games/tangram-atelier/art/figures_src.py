"""Hand-drawn silhouettes for Tangram Atelier (x right, y down).

Frame "A": the lattice where the seven pieces form a 4 x 4 square (area 16); the square piece
is a diamond. Frame "B": the lattice whose unit is the small square's side (area 8); the pieces'
legs are axis-aligned. Edges are axis-aligned or at 45 degrees with integer vertices. A figure is
a list of polygons whose union is the silhouette. `turn: 1` shows it turned 45 degrees.
art/figure_tool.py finds the hidden arrangement with the seven pieces.
"""

SQUARE = [(0, 0), (4, 0), (4, 4), (0, 4)]

FIGURES = [
    # ── Shapes ───────────────────────────────────────────────────────────────
    {"name": "Square", "chapter": "Shapes", "polys": [SQUARE]},
    {"name": "Rectangle", "chapter": "Shapes", "frame": "B", "polys": [[(0, 0), (4, 0), (4, 2), (0, 2)]]},
    {"name": "Big triangle", "chapter": "Shapes", "polys": [[(4, 0), (8, 4), (0, 4)]]},
    {"name": "Arrow", "chapter": "Shapes", "frame": "B",
     "polys": [[(0, 1), (2, 1), (2, 0), (4, 2), (2, 4), (2, 3), (0, 3)]]},
    {"name": "Diamond", "chapter": "Shapes", "turn": 1, "polys": [SQUARE]},
    {"name": "Trapezoid", "chapter": "Shapes", "frame": "B", "polys": [[(1, 0), (3, 0), (5, 2), (-1, 2)]]},
    {"name": "Parallelogram", "chapter": "Shapes", "polys": [[(0, 0), (4, 0), (8, 4), (4, 4)]]},
    {"name": "Tee", "chapter": "Shapes", "frame": "B",
     "polys": [[(0, 0), (4, 0), (4, 1), (3, 1), (3, 3), (1, 3), (1, 1), (0, 1)]]},
    {"name": "Hexagon", "chapter": "Shapes", "polys": [[(1, 0), (3, 0), (5, 2), (3, 4), (1, 4), (-1, 2)]]},
    {"name": "Right triangle", "chapter": "Shapes", "frame": "B", "polys": [[(0, 4), (4, 0), (4, 4)]]},
    {"name": "Chevron", "chapter": "Shapes", "polys": [[(0, 0), (4, 0), (6, 2), (4, 4), (0, 4), (2, 2)]]},
    {"name": "Long parallelogram", "chapter": "Shapes", "frame": "B", "polys": [[(0, 0), (4, 0), (6, 2), (2, 2)]]},
    # ── Things ───────────────────────────────────────────────────────────────
    {"name": "House", "chapter": "Things", "frame": "B",
     "polys": [[(0, 2), (2, 0), (4, 2), (3, 2), (3, 4), (1, 4), (1, 2)]]},
    {"name": "Sailboat", "chapter": "Things", "frame": "B",
     "polys": [[(2, -1), (2, 2), (-1, 2)], [(2, 1), (3, 2), (2, 2)], [(-1, 2), (3, 2), (2, 3), (0, 3)]]},
    {"name": "Rocket", "chapter": "Things", "frame": "B",
     "polys": [[(1, 0), (2, 1), (2, 3), (3, 4), (-1, 4), (0, 3), (0, 1)]]},
    {"name": "Teapot", "chapter": "Things", "frame": "B",
     "polys": [[(1, 0), (2, 0), (2, 1), (1, 1)], [(0, 1), (2, 1), (2, 3)], [(0, 1), (0, 3), (2, 3)],
               [(2, 1), (3, 2), (2, 3)], [(3, 2), (4, 1), (5, 1), (4, 2)], [(-1, 2), (0, 2), (0, 1)],
               [(2, 1), (3, 1), (3, 2)]]},
    {"name": "Hat", "chapter": "Things", "frame": "B",
     "polys": [[(1, 0), (3, 0), (3, 2), (4, 2), (4, 3), (0, 3), (0, 2), (1, 2)]]},
    {"name": "Steamship", "chapter": "Things", "frame": "B",
     "polys": [[(2, 0), (3, 0), (3, 1), (2, 1)], [(1, 1), (4, 1), (4, 2), (1, 2)], [(0, 2), (5, 2), (4, 3), (1, 3)]]},
    {"name": "Lamp", "chapter": "Things", "frame": "B",
     "polys": [[(2, 0), (3, 0), (5, 2), (0, 2)], [(2, 2), (3, 2), (3, 4), (2, 4)]]},
    {"name": "Boot", "chapter": "Things", "frame": "B",
     "polys": [[(0, 0), (2, 0), (2, 2), (4, 2), (4, 3), (0, 3)]]},
    {"name": "Teacup", "chapter": "Things", "frame": "B",
     "polys": [[(0, 0), (2, 0), (2, 2), (0, 2)], [(2, 0), (3, 1), (3, 2), (2, 1)], [(-1, 2), (3, 2), (2, 3), (0, 3)]]},
    {"name": "Bridge", "chapter": "Things", "frame": "B",
     "polys": [[(0, 0), (5, 0), (5, 2), (4, 2), (3, 1), (2, 1), (1, 2), (0, 2)]]},
    {"name": "Key", "chapter": "Things", "frame": "B",
     "polys": [[(0, 0), (2, 0), (2, 2), (0, 2)], [(2, 1), (5, 1), (5, 2), (2, 2)], [(3, 2), (4, 2), (3, 3)],
               [(4, 2), (5, 2), (5, 3)]]},
    {"name": "Bell", "chapter": "Things", "frame": "B",
     "polys": [[(1, 0), (3, 0), (3, 2), (4, 3), (0, 3), (1, 2)], [(1, 3), (3, 3), (2, 4)]]},
    {"name": "Christmas tree", "chapter": "Things", "frame": "B",
     "polys": [[(2, 0), (2, 1), (1, 1)], [(2, 0), (2, 1), (3, 1)], [(1, 1), (1, 2), (0, 2)], [(1, 1), (3, 1), (3, 2), (1, 2)],
               [(3, 1), (3, 2), (4, 2)], [(1, 2), (1, 3), (0, 3)], [(1, 2), (3, 2), (3, 3), (1, 3)], [(3, 2), (3, 3), (4, 3)],
               [(1, 3), (2, 3), (2, 4)], [(2, 3), (3, 3), (2, 4)]]},
    # ── Creatures ────────────────────────────────────────────────────────────
    {"name": "Fish", "chapter": "Creatures", "frame": "B",
     "polys": [[(1, 0), (3, 0), (4, 1), (3, 2), (1, 2), (0, 3), (0, -1)]]},
    {"name": "Cat", "chapter": "Creatures", "frame": "B",
     "polys": [[(1, 0), (1, 1), (2, 1)], [(3, 0), (3, 1), (2, 1)], [(1, 1), (3, 1), (2, 2)], [(2, 2), (2, 4), (0, 4)],
               [(2, 2), (4, 4), (2, 4)], [(4, 4), (5, 4), (5, 3), (4, 3)], [(4, 3), (5, 3), (6, 2), (5, 2)]]},
    {"name": "Bird", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 0), (2, 2), (4, 0), (4, 2), (3, 3), (2, 4), (1, 3), (0, 2)]]},
    {"name": "Rabbit", "chapter": "Creatures", "frame": "B",
     "polys": [[(1, 0), (2, 1), (2, 2), (3, 2), (4, 3), (4, 4), (1, 4), (0, 3), (1, 2)]]},
    {"name": "Turtle", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 2), (2, 2), (2, 0)], [(2, 0), (2, 2), (4, 2)], [(4, 2), (5, 2), (5, 1), (4, 1)], [(3, 1), (4, 1), (4, 2)],
               [(0, 2), (1, 2), (0, 3), (-1, 3)], [(3, 2), (4, 2), (4, 3)], [(1, 2), (3, 2), (2, 3)]]},
    {"name": "Duck", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 0), (1, 0), (1, 1), (0, 1)], [(1, 0), (2, 1), (1, 1)], [(0, 1), (1, 1), (2, 2), (1, 2)],
               [(1, 2), (3, 2), (1, 4)], [(3, 2), (3, 4), (1, 4)], [(3, 3), (5, 3), (4, 4)], [(3, 4), (4, 4), (3, 5)]]},
    {"name": "Butterfly", "chapter": "Creatures",
     "polys": [[(0, 0), (3, 3), (6, 0), (6, 4), (4, 4), (3, 5), (2, 4), (0, 4)]]},
    {"name": "Whale", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 1), (1, 0), (3, 0), (4, 1), (4, 2), (0, 2)], [(4, 1), (4, 2), (5, 2)], [(4, 1), (5, 0), (5, 1)]]},
    {"name": "Fox", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 0), (1, 1), (0, 1)], [(2, 0), (2, 1), (1, 1)], [(0, 1), (2, 1), (1, 2)], [(1, 2), (3, 4), (1, 4)],
               [(1, 2), (3, 2), (3, 4)], [(3, 3), (4, 3), (5, 4), (4, 4)], [(3, 4), (4, 4), (4, 5), (3, 5)]]},
    {"name": "Cat face", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 0), (1, 1), (3, 1), (4, 0), (4, 2), (3, 3), (1, 3), (0, 2)]]},
    {"name": "Angelfish", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 2), (1, 1), (3, 1), (4, 2), (3, 3), (1, 3)], [(4, 2), (5, 1), (5, 3)], [(1, 1), (2, 0), (3, 1)]]},
    {"name": "Lounging cat", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 0), (0, 1), (1, 1)], [(2, 0), (2, 1), (1, 1)], [(0, 1), (2, 1), (1, 2)], [(1, 2), (1, 4), (-1, 4)],
               [(1, 2), (3, 4), (1, 4)], [(-1, 4), (0, 4), (0, 5), (-1, 5)], [(3, 4), (4, 4), (5, 3), (4, 3)]]},
    {"name": "Swan", "chapter": "Creatures", "frame": "B",
     "polys": [[(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 0), (0, 1), (-1, 1)], [(1, 0), (2, 1), (2, 2), (1, 1)], [(2, 1), (2, 2), (3, 2)],
               [(2, 2), (4, 2), (4, 4)], [(4, 2), (6, 2), (4, 4)], [(5, 2), (7, 2), (6, 1)]]},
    {"name": "Goose", "chapter": "Creatures", "frame": "B",
     "polys": [[(1, 0), (1, 1), (0, 1)], [(1, 0), (2, 0), (2, 1), (1, 1)], [(1, 1), (2, 2), (2, 3), (1, 2)], [(2, 2), (4, 2), (4, 4)],
               [(2, 2), (2, 4), (4, 4)], [(4, 2), (4, 4), (5, 3)], [(0, 1), (1, 1), (1, 2)]]},
]

# ── Studies: abstract silhouettes from art/study_gen.py (regenerate studies_src.py, never edit it) ──
try:
    from studies_src import STUDIES
except ImportError:  # first run of study_gen.py
    STUDIES = []

FIGURES += [{"name": f"Study {n + 1}", "chapter": "Studies", "frame": s["frame"], "polys": s["polys"]}
            for n, s in enumerate(STUDIES)]
