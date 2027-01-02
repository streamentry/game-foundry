"""One-color icons of the scene, motion and attention games. Each follows the picture on the game's color icon."""
from __future__ import annotations

import math

from mono_kit import OVERSAMPLE, UNIT, Mono, arc, smooth


def acrostic_notes(m: Mono) -> None:
    for x, ch in ((-20, "A"), (20, "B")):
        m.box(x - 18, -34, x + 18, 4)
        m.text(x, -15, ch, 25)
    m.poly([(-36, 23), (-22, 15), (22, 15), (22, 31), (-22, 31)])
    m.line([(-22, 14), (-22, 32)], 3, 0)
    m.box(26, 15, 36, 31, 3)


def attention_span(m: Mono) -> None:
    m.ring(0, 0, 49, 7)
    m.box(-24, -24, 24, 24, 6)
    m.disc(-7, 12, 4, 0)
    m.disc(7, 12, 4, 0)


def cutting_room(m: Mono) -> None:
    m.box(-25, -42, 25, 42, 5)
    for y in range(-34, 40, 14):
        for x in (-18.5, 18.5):
            m.box(x - 3, y - 3.5, x + 3, y + 3.5, 1, 0)
    for y in (-26, 26):
        m.box(-11, y - 10, 11, y + 10, 2, 0)
    m.line([(-46, 9), (46, -9)], 15, 0)
    m.line([(-42, 8), (42, -8)], 5)


def daily_fill_in(m: Mono) -> None:
    for x, ch in ((-29, "F"), (0, "I"), (29, "T")):
        m.box(x - 13.5, -14, x + 13.5, 14, 2)
        m.text(x, 0, ch, 19)
    m.frame(-13.5, -42, 13.5, -17.5, 5, 2)
    m.line([(-11, 29), (-3, 37), (13, 21)], 7)


def daily_logic_mystery(m: Mono) -> None:
    m.box(-38, -32, -4, -10, 5)
    m.box(-38, -24, 38, 34, 5)
    m.line([(-27, 6), (-19, 15), (-5, -5)], 6.5, 0)
    m.line([(9, -3), (26, 14)], 6.5, 0)
    m.line([(26, -3), (9, 14)], 6.5, 0)


def difficult_guest(m: Mono) -> None:
    m.ring(22, 5, 14, 6)
    m.poly([(-26, -10), (22, -10), (22, 4), *arc(-2, 4, 24, 0, 180)])
    m.line([(-36, 36), (34, 36)], 7)
    for x in (-10, 7):
        m.line(smooth([(x, -19), (x + 5, -26), (x - 1, -33), (x + 4, -41)], False), 5.5)


def dust_and_gold(m: Mono) -> None:
    m.line(arc(0, 2, 38, 140, 400), 11)
    m.line([(-17, 19), (-5, 13), (-3, 2), (7, -1), (9, -12), (19, -17)], 8)


def empty_boat(m: Mono) -> None:
    m.poly([*smooth([(-40, -14), (-20, -7), (0, -5), (20, -7), (36, -14)], False), *smooth([(36, -14), (22, 8), (0, 17), (-24, 8), (-40, -14)], False)])
    m.line([(35, -13), (35, -30)], 4)
    m.disc(35, -33, 8)
    m.line(arc(0, -8, 38, 50, 130), 5)
    m.line(arc(0, -2, 47, 58, 122), 5)


def gateless_gate(m: Mono) -> None:
    m.poly([(-37, 34), (-37, -34), (37, -34), (37, 34), (26, 34), (26, -23), (-26, -23), (-26, 34)])
    m.box(-20, -17, 20, 34, 1)


def erne_spotter(m: Mono) -> None:
    """A sea eagle's head over four crossword squares."""
    for i in range(4):
        m.box(-33 + i * 17, 22, -19 + i * 17, 36, 3)
    m.poly([(-27, 16), (-29, -8), (-21, -28), (-6, -37), (9, -36), (18, -27), (19, -14), (12, -6), (11, 7), (6, 16),
            (1, 9), (-4, 16), (-9, 9), (-15, 16), (-20, 11)])
    m.poly([(17, -30), (31, -29), (40, -19), (41, -4), (35, 3), (33, -8), (26, -11), (17, -10)], halo=3)
    m.disc(5, -22, 5.5, 0)


def good_eye(m: Mono) -> None:
    m.poly(smooth([(18, -42), (38, -26), (40, 4), (24, 34), (-8, 40), (-36, 32), (-42, 12), (-28, -6), (-10, -20), (2, -36)]))
    m.line([(-40, 42), (42, -40)], 6, 0)


def goodnight_row(m: Mono) -> None:
    m.line([(-41, -5), (-5, -35), (31, -5)], 7)
    m.box(-29, -6, 19, 38, 3)
    m.poly([(-29, -3), (-5, -23), (19, -3)])
    for b in ((-17, -2, -7.5, 9), (-2.5, -2, 7, 9), (-17, 14, -7.5, 25), (-2.5, 14, 7, 25)):
        m.box(*b, 1, 0)
    m.disc(31, -28, 12)
    m.disc(25, -32, 10, 0)


def heat_run(m: Mono) -> None:
    for i, h in enumerate((10, 19, 29, 40, 52)):
        x = -37 + i * 15.5
        m.box(x, 36 - h, x + 11.5, 36, 3)
    m.poly(arc(-12, -11, 17, 180, 360))
    m.line([(-36, -20), (-43, -24)], 5)
    for a in (225, 270, 315):
        p, q = arc(-12, -11, 24, a, a + 1)[0], arc(-12, -11, 31, a, a + 1)[0]
        m.line([p, q], 5)


def hopstitch(m: Mono) -> None:
    m.star(0, 0, 49, 6, 0.66)
    m.star(0, 0, 41, 6, 0.66, 0)
    m.star(0, 0, 36, 6, 0.66)
    m.disc(0, 0, 17, 0)
    m.disc(0, 0, 13.5)
    for x in (-4.6, 4.6):
        for y in (-4.6, 4.6):
            m.disc(x, y, 2.7, 0)


def karma_ripples(m: Mono) -> None:
    for x in (-34, 2, 36):
        half = 8.5
        m.poly([(x - half, 18), (x - half, -8), (x, -20), (x + half, -8), (x + half, 18)])
    for x in (-25, 11):
        m.line(arc(x - 4, 3, 9, -40, 40), 3.6)
        m.line(arc(x - 4, 3, 16, -36, 36), 3.6)
    m.line([(-40, 29), (42, 29)], 6)


def made_by_hand(m: Mono) -> None:
    m.frame(-40, -14, 14, 38, 6, 7)
    m.line([(-27, 23), (-15, 11)], 5)
    m.turn(-45)
    m.box(-15, -11, 29, 11, 2, halo=4)
    m.poly([(32, -11), (49, 0), (32, 11)], halo=0)
    m.box(-15, -11, -5, 11, 2)
    m.line([(-3, -12), (-3, 12)], 3.5, 0)
    m.turn()


def mind_the_piano(m: Mono) -> None:
    body = [(-34, 22), (-34, -32), (-26, -42), (-10, -44), (4, -38), (10, -22), (22, -8), (34, 0), (34, 22)]
    m.poly([*body[:2], *smooth(body[1:-1], False), body[-1]])
    m.line([(-22, 12), (-22, -28)], 4, 0)
    m.line([(-9, 12), (-9, -28)], 4, 0)
    m.line([(4, 12), (4, -12)], 4, 0)
    m.line([(17, 12), (17, 2)], 4, 0)
    for i in range(6):
        x = -34 + i * 11.5
        m.box(x, 26, x + 9, 42, 1.5)


def monsoon_arcology(m: Mono) -> None:
    m.poly(arc(0, -28, 11, 180, 360))
    for y, half in ((-25, 15), (-10, 24), (5, 33)):
        m.box(-half, y, half, y + 12, 3)
        for x in range(-int(half) + 8, int(half) - 4, 10):
            m.box(x - 1.8, y + 3.5, x + 1.8, y + 9, 1, 0)
    m.line(smooth([(-38, 27), (-26, 23), (-13, 28), (0, 23), (13, 28), (26, 23), (38, 27)], False), 6)
    m.line(smooth([(-25, 39), (-13, 35), (0, 40), (13, 35), (25, 39)], False), 6)
    m.disc(31, -24, 8)


def note_and_dissolve(m: Mono) -> None:
    m.disc(-7, 7, 9)
    m.ring(-7, 7, 22, 7)
    m.ring(-7, 7, 36, 7)
    m.disc(17, -19, 11, halo=3)
    m.disc(31, -28, 5)
    m.disc(41, -24, 3.2)


def orbit_decay(m: Mono) -> None:
    m.disc(0, 0, 17)
    m.ring(0, 0, 32, 5)
    m.ring(0, 0, 49, 4)
    m.disc(21, -21, 8, halo=3)
    m.poly([(-38, -31), (-27, -20), (-38, -9), (-49, -20)], halo=2.5)
    m.poly([(-14, 32), (-4, 48), (-25, 48)], halo=2.5)


def pneuma(m: Mono) -> None:
    m.disc(0, 0, 14)
    m.ring(0, 0, 32, 11)
    m.ring(0, 0, 47, 7)


def pocket_atlas(m: Mono) -> None:
    m.ring(0, 0, 45, 6)
    m.ring(0, 0, 26, 6)
    m.disc(0, 0, 9)
    m.disc(-23, 0, 9, halo=3)
    m.disc(40, 0, 10, halo=3)


def porcelain_studio(m: Mono) -> None:
    side = smooth([(-14, -46), (-14, -36), (-30, -18), (-32, 2), (-22, 28), (-15, 44)], False)
    m.poly([*side, *[(-x, y) for x, y in reversed(side)]])
    m.line([(-40, -27), (40, -27)], 4, 0)
    m.line([(-40, 12), (40, 12)], 4, 0)
    for x in (-18, 0, 18):
        m.poly([(x, -17), (x + 6, -7), (x, 3), (x - 6, -7)], 0)
    m.line([(-17, 27), (-9, 20), (0, 27), (9, 20), (17, 27)], 4, 0)


def puffin_pier(m: Mono) -> None:
    m.disc(0, -4, 42)
    for x in (-19, 19):
        m.oval(x, -8, 13, 16, 0)
        m.disc(x * 0.84, -7, 5.5)
    m.poly([(-12, 0), (-7, -7), (0, -9), (7, -7), (12, 0), (0, 47)], halo=3.5)
    m.line([(-13, 8), (0, 3), (13, 8)], 3.5, 0)


def quiet_shot(m: Mono) -> None:
    m.disc(-22, -38, 7)
    m.line([(-22, -36), (-22, 20), (8, 20)], 6)
    m.line([(-38, 36), (-8, 6)], 8, halo=3)
    m.disc(28, 20, 17, halo=3)
    for side in range(4):
        m.turn(45 * side, 28, 20)
        m.line([(28, 7), (28, 33)], 2.8, 0)
    m.turn()
    m.disc(28, 20, 5)


def rain_garden(m: Mono) -> None:
    for x, r in ((-18, 9), (-4, 13), (12, 11), (23, 7)):
        m.disc(x, -32 - r * 0.3 + 3, r)
    m.box(-26, -33, 29, -24, 4)
    for y, stones in ((-9, (1,)), (11, (0, 3)), (31, (2,))):
        half = 42 if y < 20 else 36
        m.box(-half, y - 8, half, y + 8, 8)
        for i in range(4):
            x = (i - 1.5) * 18
            m.disc(x, y, 5.2, 0)
            if i in stones:
                m.disc(x, y, 2.9)


def ricochet_cove(m: Mono) -> None:
    m.ring(0, 0, 47, 5)
    for i in range(8):
        m.line(arc(0, 0, 30, i * 45 + 9, i * 45 + 36), 7)
    for x, y in ((-10, -6), (10, -6), (0, 10)):
        m.disc(x, y, 6.5)
    m.disc(29, -34, 9.5, halo=3)


def right_of_way(m: Mono) -> None:
    m.ring(0, 0, 49, 6)
    m.box(-37, -29, 37, 29, 7, halo=3.5)
    m.line([(-20, 0), (20, 0)], 6, 0)
    m.poly([(-29, 0), (-15, -12), (-15, 12)], 0)
    m.poly([(29, 0), (15, -12), (15, 12)], 0)


def second_arrow(m: Mono) -> None:
    m.turn(45, -2, 10)
    m.poly([(-50, 3), (-22, 3), (-22, -6), (-2, 10), (-22, 26), (-22, 17), (-50, 17)])
    m.turn()
    m.turn(-45, 4, 8)
    pts = [(6, 3), (26, 3), (26, -5), (42, 9), (26, 23), (26, 15), (6, 15)]
    m.line([*pts, pts[0]], 4.5)
    m.turn()
    m.line(arc(0, 64, 48, 232, 308), 7)


def sliding_tiles(m: Mono) -> None:
    """The fox of the Android icon, cut into four tiles; the last one is still on its way."""
    half = [(0, -14), (14, -19), (33, -38), (36, -16), (36, 8), (21, 18), (7, 38), (0, 38)]

    def side(k: int, dx: float, dy: float, top: bool) -> None:
        face = Mono()
        face.poly([(x * k, y) for x, y in half])
        face.poly([(k * 9, 12), (k * 25, 3), (k * 20, 13)], 0)
        face.box(*((-60, 0, 60, 60) if top else (-60, -60, 60, 0)), 0.1, 0)
        u = UNIT * OVERSAMPLE
        m.img.paste(255, (round(dx * u), round(dy * u)), face.img)
    for k, dx, dy, top in ((-1, -2.5, -2.5, True), (1, 2.5, -2.5, True), (-1, -2.5, 2.5, False), (1, 2.5, 7.5, False)):
        side(k, dx, dy, top)


def spark_and_ore(m: Mono) -> None:
    m.star(-10, -10, 38, 4, 0.24)
    m.star(29, -29, 11, 4, 0.3)
    rock = [(10, 18), (22, 8), (38, 14), (40, 29), (27, 40), (11, 34)]
    m.poly(rock, halo=4)
    m.line([(10, 18), (25, 22), (38, 14)], 3, 0)
    m.line([(25, 22), (27, 40)], 3, 0)


def still_house(m: Mono) -> None:
    m.box(-10, -34, 42, 18, 3)
    for r in range(3):
        for c in range(3):
            x, y = 16 + (c - 1) * 15.5, -8 + (r - 1) * 15.5
            m.box(x - 5.5, y - 5.5, x + 5.5, y + 5.5, 1, 0)
    for y in (-7, 15):
        m.line([(-44 if y < 0 else -40, y), (-8, y)], 5)
        m.ring(-25, y - 6.5, 9, 5)
    m.line([(-32, 34), (32, 34)], 6)


def stillness_detective(m: Mono) -> None:
    m.frame(-36, -36, 36, 36, 8, 2)
    m.line(smooth([(-20, 2), (-13, 13), (-6, 2), (0, -9), (6, 2), (13, 13), (20, 2)], False), 9)


def stomplands(m: Mono) -> None:
    m.box(18, -25, 38, 34, 2)
    for y in (-18, -6, 6, 18):
        m.box(25, y, 31, y + 6, 1, 0)
    m.disc(28, -36, 9)
    m.box(25.5, -38.5, 30.5, -33.5, 0.5, 0)
    m.disc(-9, 2, 28, halo=3.5)
    m.disc(-18, -5, 4.5, 0)
    m.disc(2, -5, 4.5, 0)
    m.line(arc(-8, 3, 11, 30, 150), 4, 0)
    for x in (-22, 4):
        m.box(x - 11, 28, x + 11, 41, 5, halo=3)


def this_big(m: Mono) -> None:
    m.ring(-25, -3, 13, 5.5)
    m.poly([(-16, -24), (12, -24), (18, 20), (-22, 20)], halo=3)
    m.box(-27, 16, 23, 24, 3)
    m.line([*arc(0, 2, 38, -115, 75)], 10)
    m.line([*arc(-2, 2, 36, 75, 120)], 13)
    m.poly([(-14, -34), (-32, -46), (-29, -33), (-34, -22)])
    m.poly([(-16, 26), (-36, 33), (-27, 36), (-33, 42), (-14, 42)])
    m.disc(-17, 33, 2.8, 0)


def twin_frames(m: Mono) -> None:
    m.frame(-41, -41, 13, 13, 8, 11)
    m.box(-16, -16, 44, 44, 14, 0)
    m.frame(-13, -13, 41, 41, 8, 11)


def unfollow(m: Mono) -> None:
    m.poly(smooth([(0, -34), (23, -25), (34, -2), (25, 23), (2, 33), (-25, 24), (-34, 1), (-24, -25)]))
    m.poly(smooth([(-3, -20), (16, -13), (20, 4), (8, 19), (-13, 17), (-20, -3)]), 0)
    m.disc(0, 0, 7.5)
    for side in range(4):
        m.turn(45 + 90 * side)
        m.box(-5, -50, 5, -40, 2.5)
    m.turn()


def wake_the_cat(m: Mono) -> None:
    m.poly([(-37, -44), (-10, -24), (-37, -4)])
    m.poly([(37, -44), (10, -24), (37, -4)])
    m.oval(0, 6, 41, 32)
    m.line(arc(-18, -1, 9, 15, 165), 5, 0)
    m.disc(18, 1, 11, 0)
    m.oval(18, 1, 3.6, 8)
    m.poly([(-5, 14), (5, 14), (0, 20)], 0)
    m.line(arc(-5, 21, 5, 0, 160), 3.6, 0)
    m.line(arc(5, 21, 5, 20, 180), 3.6, 0)


def whimwood(m: Mono) -> None:
    body = [(-38, -18), (-28, -31), (-14, -37), (2, -30), (12, -17), (26, -14), (44, -24), (42, -8), (30, 8), (18, 26), (0, 34), (-20, 31), (-33, 17), (-35, 0)]
    m.poly(smooth(body))
    m.poly([(-34, -24), (-48, -17), (-34, -11)], halo=0)
    m.disc(-23, -20, 4, 0)
    for x in (-10, 8):
        m.line([(x, 32), (x - 3, 43)], 6)
    m.line([(0, -40), (0, -8)], 3.5, 0)
    m.disc(5, 0, 6.5, 0)
    m.line([(0, 8), (0, 40)], 3.5, 0)
    m.line([(-40, 4), (-16, 4)], 3.5, 0)
    m.line([(5, 4), (44, 4)], 3.5, 0)
    m.line([(-16, 4), (-2, 4)], 3.5, 0)


def royal_ur(m: Mono) -> None:
    """The board's rosette in its frame: eight petals round a hollow heart."""
    m.frame(-46, -46, 46, 46, 6, 10)
    for i in range(8):
        a = math.radians(i * 45)
        x, y = math.cos(a), math.sin(a)
        m.line([(12 * x, 12 * y), (29 * x, 29 * y)], 11)
    m.disc(0, 0, 12)
    m.disc(0, 0, 5, 0)


DESIGNS = {name.replace("_", "-"): fn for name, fn in list(globals().items())
           if callable(fn) and getattr(fn, "__module__", "") == __name__ and not name.startswith("_")}
