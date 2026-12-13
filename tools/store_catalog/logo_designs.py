"""Hand-designed logos for the games whose generated logo is missing.

Usage: python3 tools/store_catalog/logo_designs.py <out_dir> [slug ...]
Writes <out_dir>/<slug>.png (1024x1024 RGB). Skips slugs that already exist
unless --force is passed.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from logo_kit import CORAL, CREAM, GOLD, INK, Logo, center, grid_boxes, hexc


def nonogram_canvas(L: Logo) -> None:
    L.tile((212, 212, 812, 812), fill=CREAM, radius=40)
    heart = ["01010", "11111", "11111", "01110", "00100"]
    cells = grid_boxes(5, 5, 312, 312, 88, 8)
    for (r, c), b in cells.items():
        on = heart[r][c] == "1"
        L.tile(b, fill=CORAL if on else hexc("#E9E1CC"), radius=14, shadow=False, highlight=on)
    for c, clue in enumerate(["1", "4", "4", "4", "1"]):
        L.text(center(cells[(0, c)])[0], 270, clue, 34, fill=hexc("#5A6070"))
    for r, clue in enumerate(["1 1", "5", "5", "3", "1"]):
        L.text(266, center(cells[(r, 0)])[1], clue, 30, fill=hexc("#5A6070"))


def nurikabe_bay(L: Logo) -> None:
    sea, sand = hexc("#1E5F86"), hexc("#F1DDB0")
    layout = ["SS#", "#S#", "#S2"]
    layout = [["3", ".", "#"], ["#", "#", "."], ["#", "2", "#"]]
    for (r, c), b in grid_boxes(3, 3, 222, 222, 180, 20).items():
        v = layout[r][c]
        if v == "#":
            L.tile(b, fill=sea, radius=30, highlight=False)
        else:
            L.tile(b, fill=sand, radius=30)
            if v != ".":
                L.text(*center(b), v, 110, fill=hexc("#16405C"))


def odd_bloom(L: Logo) -> None:
    def flower(cx, cy, r, petals, petal, core):
        for i in range(petals):
            a = 2 * math.pi * i / petals - math.pi / 2
            L.circle(cx + math.cos(a) * r * 0.55, cy + math.sin(a) * r * 0.55, r * 0.42, petal)
        L.circle(cx, cy, r * 0.3, core)
    for (r, c), b in grid_boxes(3, 3, 222, 222, 180, 20).items():
        L.tile(b, fill=CREAM, radius=36)
        cx, cy = center(b)
        if (r, c) == (1, 2):
            flower(cx, cy, 70, 6, CORAL, GOLD)
        else:
            flower(cx, cy, 70, 5, hexc("#F0C978"), hexc("#B5643C"))


def one_path(L: Logo) -> None:
    pts = [(312, 300), (712, 300), (812, 512), (712, 724), (312, 724), (212, 512)]
    order = [0, 1, 2, 3, 4, 5, 0, 3]
    L.line([pts[i] for i in order], fill=GOLD, width=34, glow=(236, 184, 76, 120))
    for x, y in pts:
        L.circle(x, y, 46, CREAM, shadow=True)
        L.circle(x, y, 18, hexc("#1F4A52"))


def pipe_garden(L: Logo) -> None:
    for (r, c), b in grid_boxes(3, 3, 222, 222, 180, 20).items():
        L.tile(b, fill=hexc("#E8E0C8"), radius=30)
    copper = hexc("#C97B45")
    path = [(122, 312), (312, 312), (312, 512), (512, 512), (512, 712), (712, 712)]
    L.line(path, fill=hexc("#8E4E25"), width=78)
    L.line(path, fill=copper, width=58)
    L.line([(x, y - 12) for x, y in path], fill=(236, 170, 120), width=14)
    L.leaf(760, 660, 62, -50, hexc("#5FAE5C"))
    L.leaf(790, 700, 46, 10, hexc("#82C46B"))


def quiet_camp(L: Logo) -> None:
    cells = grid_boxes(3, 3, 222, 222, 180, 20)
    for b in cells.values():
        L.tile(b, fill=hexc("#EEE6CF"), radius=30)

    def tree(b):
        cx, cy = center(b)
        L.tile((cx - 10, cy + 20, cx + 10, cy + 70), fill=hexc("#7A5232"), radius=6, shadow=False, highlight=False)
        L.circle(cx, cy - 8, 58, hexc("#3E8A4B"), shadow=True)
        L.circle(cx - 18, cy - 26, 22, hexc("#58A660"))

    def tent(b):
        cx, cy = center(b)
        L.polygon([(cx - 72, cy + 52), (cx, cy - 64), (cx + 72, cy + 52)], hexc("#E39A4D"), shadow=True)
        L.polygon([(cx - 22, cy + 52), (cx, cy + 4), (cx + 22, cy + 52)], hexc("#7C3F1E"))
    tree(cells[(0, 0)]); tent(cells[(0, 1)]); tent(cells[(2, 1)]); tree(cells[(2, 2)])


def quiet_shot(L: Logo) -> None:
    L.tile((780, 180, 830, 844), fill=CREAM, radius=24)
    for i, r in enumerate((120, 84, 48)):
        L.circle(372, 286, r, CREAM if i % 2 == 0 else hexc("#2B3A5C"))
    L.circle(372, 286, 20, CORAL)
    dash = [(270, 790), (760, 520), (372, 286)]
    for (x0, y0), (x1, y1) in zip(dash, dash[1:]):
        n = 9
        for k in range(n):
            if k % 2 == 0:
                a, b = k / n, (k + 1) / n
                L.line([(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a), (x0 + (x1 - x0) * b, y0 + (y1 - y0) * b)],
                       fill=hexc("#F6C27A"), width=16)
    L.circle(270, 790, 58, CORAL, shadow=True)
    L.circle(252, 770, 18, (255, 196, 180))


def renzoku_meadow(L: Logo) -> None:
    cells = grid_boxes(2, 2, 252, 252, 240, 40)
    for (r, c), b in cells.items():
        L.tile(b, fill=CREAM, radius=40)
        L.text(*center(b), "34 21"[r * 3 + c], 150)
    yb = hexc("#F2CE3E")
    L.tile((492, 340, 532, 444), fill=yb, radius=16, shadow=False)
    L.tile((492, 620, 532, 724), fill=yb, radius=16, shadow=False)
    L.tile((580, 492, 684, 532), fill=yb, radius=16, shadow=False)


def ripple_rooms(L: Logo) -> None:
    for i, r in enumerate((420, 340, 260)):
        L.circle(512, 512, r, None, outline=(160, 214, 240, 70 + i * 40), width=10)
    cells = grid_boxes(2, 2, 292, 292, 210, 20)
    vals = {(0, 0): "1", (0, 1): "2", (1, 1): "1"}
    for k, b in cells.items():
        L.tile(b, fill=CREAM if k in vals else hexc("#8ED0F0"), radius=36)
        if k in vals:
            L.text(*center(b), vals[k], 140, fill=hexc("#17406A"))


def shikaku_garden(L: Logo) -> None:
    rects = [((212, 212, 532, 432), hexc("#A9CF83"), "4"), ((552, 212, 812, 532), hexc("#F1DDA4"), "4"),
             ((212, 452, 532, 812), hexc("#E9C46A"), "6"), ((552, 552, 812, 812), hexc("#CFE3B0"), "2")]
    for box, fill, num in rects:
        L.tile(box, fill=fill, radius=36)
        L.text(*center(box), num, 120, fill=hexc("#2E4A22"))


def skyline_steps(L: Logo) -> None:
    heights = [300, 480, 380, 560]
    for i, h in enumerate(heights):
        x0 = 232 + i * 150
        top = 812 - h
        L.tile((x0, top, x0 + 130, 812), fill=hexc("#F08A4B") if i != 3 else GOLD, radius=22)
        for wy in range(top + 40, 790, 70):
            L.tile((x0 + 38, wy, x0 + 92, wy + 30), fill=hexc("#FFE3B8"), radius=8, shadow=False, highlight=False)
    L.tile((196, 830, 828, 846), fill=CREAM, radius=8, shadow=False)
    L.circle(268, 300, 64, CREAM, shadow=True)
    L.text(268, 300, "4", 84)


def sliding_tiles(L: Logo) -> None:
    wood, dark = hexc("#E8C99A"), hexc("#7A4E2C")
    L.tile((196, 196, 828, 828), fill=hexc("#5A3A22"), radius=48, highlight=False)
    nums = ["123", "456", "78 "]
    for (r, c), b in grid_boxes(3, 3, 226, 226, 184, 16).items():
        n = nums[r][c]
        if n == " ":
            L.tile(b, fill=hexc("#4A2F1B"), radius=26, shadow=False, highlight=False)
            continue
        if n == "8":
            b = (b[0] + 40, b[1], b[2] + 40, b[3])
        L.tile(b, fill=wood, radius=28)
        L.text(*center(b), n, 104, fill=dark)


def star_atlas(L: Logo) -> None:
    cells = grid_boxes(4, 4, 232, 232, 130, 10)
    for b in cells.values():
        L.tile(b, fill=hexc("#1C2654"), radius=18, shadow=False, highlight=False,
               outline=(120, 140, 210), width=2)
    for x0, y0, x1, y1 in ((232, 232, 512, 512), (512, 232, 792, 372), (512, 372, 792, 792), (232, 512, 512, 792)):
        L.tile((x0 + 4, y0 + 4, x1 - 4, y1 - 4), fill=None, radius=22, shadow=False, highlight=False,
               outline=(246, 214, 120), width=8)
    for r, c in ((0, 1), (1, 3), (2, 0), (3, 2)):
        L.star(*center(cells[(r, c)]), 50, hexc("#F7D774"))


def takuzu_lab(L: Logo) -> None:
    pattern = ["ABAB", "BAAB", "ABBA", "BABA"]
    for (r, c), b in grid_boxes(4, 4, 222, 222, 130, 16).items():
        L.tile(b, fill=hexc("#EDE7DA"), radius=24)
        cx, cy = center(b)
        L.circle(cx, cy, 42, CORAL if pattern[r][c] == "A" else hexc("#2F4858"))


def thermometer_studio(L: Logo) -> None:
    for i, fill in enumerate((0.85, 0.5, 0.7)):
        x = 312 + i * 200
        L.tile((x - 50, 210, x + 50, 700), fill=CREAM, radius=50)
        L.circle(x, 730, 92, CREAM, shadow=True)
        top = 700 - (700 - 260) * fill
        L.tile((x - 26, top, x + 26, 720), fill=hexc("#F2869A"), radius=26, shadow=False, highlight=False)
        L.circle(x, 730, 66, hexc("#F2869A"))
        L.circle(x - 22, 708, 16, (255, 200, 210))


def vowel_garden(L: Logo) -> None:
    letters = "BLOOM"
    for i, ch in enumerate(letters):
        x0 = 142 + i * 152
        vowel = ch in "AEIOU"
        L.tile((x0, 420, x0 + 136, 556), fill=GOLD if vowel else CREAM, radius=28)
        L.text(x0 + 68, 490, ch, 92, fill=hexc("#1F4D33"))
        if vowel:
            L.line([(x0 + 68, 420), (x0 + 68, 330)], fill=hexc("#5FAE5C"), width=14)
            L.leaf(x0 + 96, 350, 40, -30, hexc("#7CC46A"))
            L.leaf(x0 + 40, 372, 34, 210, hexc("#5FAE5C"))
    L.tile((120, 600, 904, 630), fill=hexc("#8B5E34"), radius=14, shadow=False, highlight=False)


def word_ladder_lane(L: Logo) -> None:
    rail = hexc("#C48A4C")
    L.tile((208, 150, 240, 874), fill=rail, radius=16)
    L.tile((784, 150, 816, 874), fill=rail, radius=16)
    words = [("COLD", None), ("CORD", 2), ("WORD", 0)]
    for i, (w, hi) in enumerate(words):
        y0 = 216 + i * 214
        for j, ch in enumerate(w):
            x0 = 262 + j * 130
            L.tile((x0, y0, x0 + 112, y0 + 150), fill=GOLD if j == hi else CREAM, radius=24)
            L.text(x0 + 56, y0 + 78, ch, 88, fill=hexc("#4A2A12"))


def word_search_shores(L: Logo) -> None:
    rows = ["SEAW", "TAVE", "ORSN", "MDUE"]
    cells = grid_boxes(4, 4, 232, 232, 130, 10)
    L.tile((222, 222, 802, 372), fill=hexc("#F3C77A"), radius=75, shadow=False, highlight=False)
    for (r, c), b in cells.items():
        L.text(*center(b), rows[r][c], 84, fill=hexc("#0F3D4C") if r == 0 else CREAM)
    L.line([(150, 860), (300, 830), (450, 860), (600, 830), (750, 860), (874, 836)], fill=(160, 220, 230), width=12)


def word_square_studio(L: Logo) -> None:
    rows = ["ART", "RUE", "TEN"]
    for (r, c), b in grid_boxes(3, 3, 222, 222, 180, 20).items():
        L.tile(b, fill=GOLD if r == c else CREAM, radius=34)
        L.text(*center(b), rows[r][c], 112, fill=hexc("#3A1C5C"))



def _spade(L: Logo, cx: float, cy: float, r: float, fill) -> None:
    """A spade drawn from shapes: two lobes, a point and a flared stem."""
    L.circle(cx - r * 0.52, cy + r * 0.18, r * 0.56, fill)
    L.circle(cx + r * 0.52, cy + r * 0.18, r * 0.56, fill)
    L.polygon([(cx, cy - r * 1.18), (cx - r * 1.05, cy + r * 0.05), (cx + r * 1.05, cy + r * 0.05)], fill)
    L.polygon([(cx, cy + r * 0.1), (cx - r * 0.42, cy + r * 1.2), (cx + r * 0.42, cy + r * 1.2)], fill)


def spades_table(L: Logo) -> None:
    back, brass, ivory, ink = hexc("#2E5560"), hexc("#F2C14E"), hexc("#FBF7EE"), hexc("#1E2629")
    L.tile((190, 170, 650, 790), fill=back, radius=46, outline=brass, width=10, highlight=False)
    L.tile((360, 240, 830, 870), fill=ivory, radius=46, highlight=False)
    L.text(450, 340, "A", 120, fill=ink)
    _spade(L, 600, 560, 150, ink)


def _heart(L: Logo, cx: float, cy: float, r: float, fill) -> None:
    """A heart drawn from shapes: two lobes and a point."""
    L.circle(cx - r * 0.5, cy - r * 0.2, r * 0.56, fill)
    L.circle(cx + r * 0.5, cy - r * 0.2, r * 0.56, fill)
    L.polygon([(cx - r * 1.04, cy - r * 0.02), (cx + r * 1.04, cy - r * 0.02), (cx, cy + r * 1.15)], fill)


def hearts_table(L: Logo) -> None:
    back, gold, ivory, rose, ink = hexc("#6B2D3E"), hexc("#F0C05A"), hexc("#FBF7EE"), hexc("#B3263F"), hexc("#2A1F24")
    L.tile((190, 170, 650, 790), fill=back, radius=46, outline=gold, width=10, highlight=False)
    L.tile((360, 240, 830, 870), fill=ivory, radius=46, highlight=False)
    L.text(450, 340, "A", 120, fill=rose)
    _heart(L, 600, 560, 160, rose)


def euchre_table(L: Logo) -> None:
    """The right bower: a jack on an amber trump disc, with a star for the call."""
    amber, ivory, ink, navy = hexc("#E8A93C"), hexc("#FBF7EE"), hexc("#1C2230"), hexc("#2D4370")
    L.circle(512, 520, 360, amber, shadow=True)
    L.circle(512, 520, 300, navy, outline=ivory, width=10)
    L.tile((372, 290, 652, 700), fill=ivory, radius=40, highlight=False)
    L.text(512, 420, "J", 250, fill=ink)
    L.star(512, 620, 62, amber, shadow=False)


def freecell_table(L: Logo) -> None:
    """Four free cells across the top, one card parked: the ace of hearts leading the stack."""
    slot, ivory, rose, ink, coral = hexc("#7FB3BC"), hexc("#FBF7EE"), hexc("#B3263F"), hexc("#1C2230"), hexc("#F08A5D")
    for k in range(4):
        L.tile((150 + k * 190, 170, 300 + k * 190, 400), fill=hexc("#14505F"), radius=28, outline=slot, width=6, shadow=False, highlight=False)
    L.tile((150, 170, 300, 400), fill=ivory, radius=28, highlight=False)
    L.text(190, 215, "A", 60, fill=rose)
    L.tile((300, 470, 740, 900), fill=ivory, radius=46, outline=coral, width=12, highlight=False)
    L.text(360, 540, "K", 110, fill=ink)
    _heart(L, 560, 720, 130, rose)


def pyramid_table(L: Logo) -> None:
    """A pyramid of cards, the apex lit saffron."""
    ivory, sf = hexc("#FBF7EE"), hexc("#F5A524")
    rows = [1, 2, 3, 4]
    for r, n in enumerate(rows):
        for k in range(n):
            cx = 512 + (k - (n - 1) / 2) * 190
            y = 190 + r * 170
            L.tile((cx - 80, y, cx + 80, y + 250), fill=ivory, radius=26, outline=sf if r == 0 else None, width=10, highlight=False)


def tripeaks_table(L: Logo) -> None:
    """Three stepped peaks of cards, the front row face up."""
    ivory, am, back = hexc("#FBF7EE"), hexc("#F2B544"), hexc("#6B2D4E")
    w, h, gap = 84, 120, 96
    for px in (230, 512, 794):
        for r in range(3):
            y = 380 + r * 105
            for k in range(r + 1):
                cx = px + (k - r / 2) * gap
                front = r == 2
                L.tile((cx - w / 2, y, cx + w / 2, y + h), fill=ivory if front else back, radius=16,
                       outline=None if front else am, width=5, highlight=False)


def gin_rummy_table(L: Logo) -> None:
    """A fanned hand with a brass run bar."""
    ivory, brass = hexc("#FAF3E4"), hexc("#D9A441")
    for k in range(5):
        x = 170 + k * 130
        L.tile((x, 300 + abs(k - 2) * 28, x + 190, 720 + abs(k - 2) * 28), fill=ivory, radius=26, highlight=False)
    L.tile((200, 800, 824, 850), fill=brass, radius=25, highlight=False)


def four_in_a_row_table(L: Logo) -> None:
    """A teal board with four coral discs in a diagonal line and a gold winning stroke."""
    board, hole, coral, cream, gold = hexc("#14505F"), hexc("#072228"), hexc("#F26B5B"), hexc("#F6EBD3"), hexc("#F2C14E")
    L.tile((130, 170, 894, 854), fill=board, radius=64, highlight=True)
    cells = grid_boxes(4, 4, 200, 240, 140, 24)
    win = {(3, 0), (2, 1), (1, 2), (0, 3)}
    ring = {(3, 1), (2, 2), (3, 2), (2, 0)}
    for (r, c), b in cells.items():
        cx, cy = center(b)
        if (r, c) in win:
            L.circle(cx, cy, 58, coral, shadow=True)
        elif (r, c) in ring:
            L.circle(cx, cy, 58, cream, shadow=True)
            L.circle(cx, cy, 34, cream, outline=hole, width=10)
        else:
            L.circle(cx, cy, 58, hole)
    a, b = center(cells[(3, 0)]), center(cells[(0, 3)])
    L.line([a, b], fill=gold, width=16, glow=gold)


def mine_sweep_table(L: Logo) -> None:
    """Paper grid with a persimmon flag, a number and a lit safe square."""
    paper, dug, ink, pers, green = hexc("#F1E7D0"), hexc("#D3C49C"), hexc("#1E2A38"), hexc("#D9532B"), hexc("#2E6B3F")
    cells = grid_boxes(3, 3, 212, 212, 180, 20)
    for (r, c), b in cells.items():
        L.tile(b, fill=dug if (r + c) % 2 else paper, radius=26, highlight=False)
    L.text(*center(cells[(0, 0)]), "1", 120, fill=hexc("#2D5FA8"))
    L.text(*center(cells[(1, 2)]), "2", 120, fill=green)
    fx, fy = center(cells[(1, 1)])
    L.polygon([(fx - 28, fy - 62), (fx + 52, fy - 34), (fx - 28, fy - 6)], pers)
    L.line([(fx - 28, fy - 62), (fx - 28, fy + 62)], fill=ink, width=14)
    L.line([(fx - 62, fy + 64), (fx + 8, fy + 64)], fill=ink, width=14)
    b = cells[(2, 0)]
    L.tile(b, fill=paper, radius=26, outline=pers, width=10, highlight=False)


def dominoes_table(L: Logo) -> None:
    """Two ivory domino tiles meeting end to end, 6-4 and 4-2, on green felt."""
    ivory, ink, gold = hexc("#F6EDD6"), hexc("#1B1F1D"), hexc("#C9892B")
    pips = {2: [(0, 0), (2, 2)], 4: [(0, 0), (2, 0), (0, 2), (2, 2)], 6: [(0, 0), (0, 1), (0, 2), (2, 0), (2, 1), (2, 2)]}

    def tile(x0, y0, a, b):
        L.tile((x0, y0, x0 + 520, y0 + 260), fill=ivory, radius=40, highlight=False)
        L.line([(x0 + 260, y0 + 30), (x0 + 260, y0 + 230)], fill=gold, width=8)
        for half, n in ((0, a), (1, b)):
            for (c, r) in pips[n]:
                L.circle(x0 + half * 260 + 55 + c * 75, y0 + 55 + r * 75 if False else y0 + 50 + r * 80, 22, ink)

    tile(250, 250, 6, 4)
    tile(254, 540, 4, 2)


def ten_pair_table(L: Logo) -> None:
    """Sage number tiles: a 3 and a 7 that make ten, linked by a saffron bar."""
    sage, ink, saffron, dim = hexc("#8DB39A"), hexc("#1B261F"), hexc("#F0B13A"), hexc("#3A322D")
    cells = grid_boxes(3, 3, 212, 212, 180, 20)
    for (r, c), b in cells.items():
        L.tile(b, fill=dim, radius=28, shadow=False, highlight=False)
    for (r, c), n in (((0, 0), "3"), ((2, 2), "7")):
        b = cells[(r, c)]
        L.tile(b, fill=sage, radius=28)
        L.text(*center(b), n, 120, fill=ink)
    a, b = center(cells[(0, 0)]), center(cells[(2, 2)])
    L.line([(a[0] + 70, a[1] + 70), (b[0] - 70, b[1] - 70)], fill=saffron, width=22, glow=saffron)


def crazy_eights_table(L: Logo) -> None:
    """An ivory card with a big 8 and an amber suit ring on plum."""
    ivory, ink, amber, berry = hexc("#FBF6E9"), hexc("#1F1630"), hexc("#F2B24A"), hexc("#7A2E5A")
    L.tile((250, 250, 640, 800), fill=berry, radius=48)
    L.tile((384, 224, 774, 774), fill=ivory, radius=48)
    L.text(579, 470, "8", 360, fill=ink)
    L.circle(579, 690, 38, amber)


def backgammon_table(L: Logo) -> None:
    """Teal and rust triangles with a bone checker and a ringed ebony checker."""
    teal, rust, bone, ebony, gold = hexc("#2F7F86"), hexc("#C25A32"), hexc("#F4E8D2"), hexc("#1E1410"), hexc("#E3B04B")
    for i in range(5):
        x = 150 + i * 150
        col = teal if i % 2 == 0 else rust
        L.polygon([(x, 830), (x + 150, 830), (x + 75, 330)], col)
    L.circle(375, 760, 70, bone, shadow=True)
    L.circle(525, 760, 70, ebony, shadow=True, outline=bone, width=12)
    L.circle(375, 620, 70, bone, shadow=True)
    L.tile((130, 830, 894, 860), fill=gold, radius=14, shadow=False, highlight=False)


def canasta_table(L: Logo) -> None:
    """Three fanned ivory cards with a brass star (wild) on felt."""
    ivory, ink, brass, ox = hexc("#F8F1DE"), hexc("#1F2A22"), hexc("#CFA24A"), hexc("#6B1D2A")
    L.tile((220, 280, 560, 780), fill=ox, radius=44)
    L.tile((340, 250, 680, 750), fill=ivory, radius=44)
    L.tile((460, 220, 800, 720), fill=ivory, radius=44)
    L.text(630, 400, "2", 260, fill=ink)
    L.circle(630, 600, 46, brass)


def chess_puzzles_table(L: Logo) -> None:
    """A slate and cream board with a dark king and an ember check ring."""
    cream, slate, ember, ink = hexc("#ECE4D2"), hexc("#758A9E"), hexc("#E8663C"), hexc("#1B2128")
    cells = grid_boxes(3, 3, 212, 212, 200, 0)
    for (r, c), b in cells.items():
        L.tile(b, fill=cream if (r + c) % 2 == 0 else slate, radius=0, shadow=False, highlight=False)
    L.circle(512, 512, 150, None, outline=ember, width=20)
    L.polygon([(412, 700), (612, 700), (580, 640), (444, 640)], ink)
    L.polygon([(448, 640), (576, 640), (556, 520), (468, 520)], ink)
    L.circle(512, 480, 52, ink)
    L.tile((498, 372, 526, 440), fill=ink, radius=6, shadow=False, highlight=False)
    L.tile((476, 392, 548, 418), fill=ink, radius=6, shadow=False, highlight=False)


def killer_sudoku_table(L: Logo) -> None:
    """A paper grid with a dashed violet cage and a sum."""
    paper, ink, violet, cell = hexc("#F1EEE5"), hexc("#1D2327"), hexc("#4A3FA6"), hexc("#FBF9F2")
    cells = grid_boxes(3, 3, 212, 212, 200, 0)
    for (r, c), b in cells.items():
        L.tile(b, fill=cell, radius=0, shadow=False, highlight=False)
    for i in range(4):
        v = 212 + i * 200
        L.tile((v - 3, 212, v + 3, 812), fill=ink, radius=0, shadow=False, highlight=False)
        L.tile((212, v - 3, 812, v + 3), fill=ink, radius=0, shadow=False, highlight=False)
    L.tile((232, 232, 596, 396), fill=None, radius=14, shadow=False, highlight=False, outline=violet, width=10)
    L.text(292, 290, "17", 84, fill=violet)
    L.text(512, 512, "9", 170, fill=ink)


DESIGNS = {
    "killer-sudoku-table": ("#F1EEE5", "#E2DECF", killer_sudoku_table),
    "chess-puzzles-table": ("#27323D", "#18212A", chess_puzzles_table),
    "canasta-table": ("#0F4630", "#09301F", canasta_table),
    "backgammon-table": ("#4A2E1F", "#2B1A11", backgammon_table),
    "crazy-eights-table": ("#3A2A5C", "#231838", crazy_eights_table),
    "ten-pair-table": ("#2B2623", "#1B1613", ten_pair_table),
    "dominoes-table": ("#1F3A33", "#14261F", dominoes_table),
    "mine-sweep-table": ("#F1E7D0", "#E8DCBF", mine_sweep_table),
    "four-in-a-row-table": ("#0E3B43", "#072228", four_in_a_row_table),
    "gin-rummy-table": ("#4A1426", "#2B0A16", gin_rummy_table),
    "tripeaks-table": ("#123B2B", "#0B2A1E", tripeaks_table),
    "pyramid-table": ("#1D2455", "#121738", pyramid_table),
    "freecell-table": ("#0E3D4A", "#082A33", freecell_table),
    "euchre-table": ("#1E2B45", "#141D31", euchre_table),
    "hearts-table": ("#5A2638", "#2A1420", hearts_table),
    "nonogram-canvas": ("#2E3A46", "#1A222B", nonogram_canvas),
    "nurikabe-bay": ("#2A86B0", "#103E5C", nurikabe_bay),
    "odd-bloom": ("#8E3358", "#4E1530", odd_bloom),
    "one-path": ("#2A5A62", "#102E33", one_path),
    "pipe-garden": ("#3D7A4C", "#1A3D25", pipe_garden),
    "quiet-camp": ("#5B7D38", "#2A3F18", quiet_camp),
    "quiet-shot": ("#3B4E7A", "#1A2340", quiet_shot),
    "renzoku-meadow": ("#7A8A2C", "#3D4712", renzoku_meadow),
    "ripple-rooms": ("#2E6EA6", "#103154", ripple_rooms),
    "shikaku-garden": ("#4E7D33", "#223E14", shikaku_garden),
    "skyline-steps": ("#2E3360", "#11132C", skyline_steps),
    "sliding-tiles": ("#7A5236", "#3E2716", sliding_tiles),
    "star-atlas": ("#1A2560", "#070B2A", star_atlas),
    "spades-table": ("#2B5A61", "#10262A", spades_table),
    "takuzu-lab": ("#3C5668", "#1A2A36", takuzu_lab),
    "thermometer-studio": ("#A33445", "#5A1220", thermometer_studio),
    "vowel-garden": ("#3D8A5C", "#1A4A2E", vowel_garden),
    "word-ladder-lane": ("#8A5528", "#45270E", word_ladder_lane),
    "word-search-shores": ("#237488", "#0C3A48", word_search_shores),
    "word-square-studio": ("#6A34A0", "#2E1252", word_square_studio),
}


def main(argv: list[str]) -> int:
    force = "--force" in argv
    argv = [a for a in argv if a != "--force"]
    out = Path(argv[0])
    for slug in argv[1:] or sorted(DESIGNS):
        target = out / f"{slug}.png"
        if target.exists() and not force:
            continue
        top, bottom, fn = DESIGNS[slug]
        logo = Logo(top, bottom)
        fn(logo)
        logo.save(target)
        print("logo", slug)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
