#!/usr/bin/env python3
"""Generate and verify the Word Search Shores boards (levels 1..60).

Stdlib only and deterministic (fixed seed). Levels 1..6 are the original
boards already in games/word-search-shores/scripts/level_factory.gd and are
kept verbatim. Levels 7..60 are generated from hand-curated, everyday English
word themes (kitchen, garden, weather, ...). Outputs:

  python3 tools/levelgen/word-search-shores.py          -> summary + constant
  python3 tools/levelgen/word-search-shores.py --write  -> also rewrites the factory

Model (matches games/word-search-shores/scripts/rules.gd):
  * the board is a 6x6 grid; a target word is found by tapping the two ends
    of a straight horizontal, vertical or diagonal segment, in either order;
  * match_paths(word) counts ordered cell pairs (a, b) whose straight reading
    from a to b equals the word. Each target must have exactly one.

Breathers (QA L6): breather_order() reorders the sixty boards after they are
built. Board contents never change; only positions do. Tier bands stay in
order (1-20, 21-40, 41-60) and breathers sit at boards 9, 18, 27, 36, 45, 54.
board_score() defines difficulty; see breather_order() for the placement rule.

Checks (fatal on failure):
  * every level has 36 letters A-Z and three distinct words of 3..6 letters;
  * each word has exactly one ordered straight-line match in the grid (this
    also rules out a second copy of the word written backwards);
  * no straight reading of 3..6 letters, in any direction, is on the blocklist
    of offensive words (filler letters included);
  * the stored reference path for each word starts and ends on its match;
  * no two boards are the same under the eight grid symmetries with the same
    word set, and level names are unique.
"""
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "word-search-shores" / "scripts" / "level_factory.gd"

SEED = 20261129
SIZE = 6
CELLS = SIZE * SIZE
TOTAL = 60
ORIGINAL = 6  # boards already shipped; their content is kept verbatim
BREATHER_AT = (9, 18, 27, 36, 45, 54)  # 1-based breather boards (QA L6)
ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

ORTHOGONAL = [(0, 1), (1, 0), (0, -1), (-1, 0)]
ALL_DIRECTIONS = ORTHOGONAL + [(1, 1), (1, -1), (-1, 1), (-1, -1)]

# Difficulty ramp over the new boards: tier 1 short words in straight lines
# only; tier 2 adds diagonals and longer words; tier 3 longer words, all
# directions, and words may cross.
def tier_of(index: int) -> int:
    return 1 if index < 20 else (2 if index < 40 else 3)

TIER_LENGTHS = {1: (3, 4), 2: (4, 5), 3: (5, 6)}
TIER_DIRECTIONS = {1: ORTHOGONAL, 2: ALL_DIRECTIONS, 3: ALL_DIRECTIONS}
TIER_CROSSING = {1: False, 2: True, 3: True}

THEME_ORDER = ["kitchen", "garden", "weather", "travel", "music",
               "sea", "home", "animals", "stars"]

# Curated common words only. Every word is 3..6 letters, A-Z, and everyday.
THEMES = {
    "kitchen": {
        "titles": ["Pantry Shelf", "Warm Oven", "Supper Table",
                   "Kettle Corner", "Saucepan Row", "Bread Basket"],
        "words": ["BREAD", "BUTTER", "SPOON", "PLATE", "KNIFE", "OVEN", "SUGAR",
                  "PEPPER", "CHEESE", "APPLE", "LEMON", "PEACH", "PEAR", "GRAPE",
                  "MELON", "CREAM", "SOUP", "RICE", "PASTA", "TOAST", "FORK",
                  "BOWL", "CAKE", "PIE", "JAM", "EGG", "MILK", "HONEY",
                  "KETTLE", "SAUCE", "MUFFIN"],
    },
    "garden": {
        "titles": ["Potting Bench", "Clover Patch", "Hedge Lane",
                   "Honey Hive", "Tulip Border", "Spade and Hose"],
        "words": ["GRASS", "HOSE", "ROSE", "BEE", "FERN", "PETAL", "SOIL",
                  "BENCH", "FENCE", "HIVE", "TULIP", "DAISY", "LILY", "CLOVER",
                  "BERRY", "HOE", "PATIO", "POND", "BUSH", "SPADE", "BLOOM",
                  "BASIL", "MINT", "THYME", "STEM", "LEAVES", "ORCHID", "PLANT"],
    },
    "weather": {
        "titles": ["Cloud Watch", "Frost Morning", "Breezy Hill",
                   "Storm Front", "Foggy Pier", "Thaw Week"],
        "words": ["CLOUD", "STORM", "SNOW", "FROST", "FOG", "HAIL", "BREEZE",
                  "SLEET", "MIST", "SHOWER", "FLOOD", "HEAT", "SUNNY", "THAW",
                  "GUST", "CHILL", "FREEZE", "RAINY", "WINDY"],
    },
    "travel": {
        "titles": ["Station Platform", "Ticket Gate", "Road Trip",
                   "Hotel Lobby", "Tram Stop", "Harbor Ferry"],
        "words": ["TRAIN", "BUS", "CAR", "PLANE", "MAP", "TRIP", "HOTEL", "RIDE",
                  "TOUR", "BAG", "TICKET", "ROUTE", "GATE", "ROAD", "BRIDGE",
                  "FERRY", "TAXI", "CAMP", "VIEW", "TRAVEL", "TRAM", "COACH",
                  "CABIN", "STOP", "PORT", "SIGN"],
    },
    "music": {
        "titles": ["Drum Circle", "Piano Room", "Choir Loft",
                   "Brass Band", "Violin Hall", "Sound Check"],
        "words": ["DRUM", "PIANO", "SONG", "FLUTE", "HARP", "TUNE", "CHORD",
                  "VOICE", "BAND", "BEAT", "NOTE", "STRING", "MUSIC", "SING",
                  "CELLO", "OBOE", "MELODY", "CHOIR", "RHYTHM", "TEMPO",
                  "VIOLIN", "BASS", "HORN", "LYRIC", "STAGE"],
    },
    "sea": {
        "titles": ["Coral Cove", "Tide Pool", "Lagoon Walk",
                   "Harbor Light", "Pier End", "Sailing Day"],
        "words": ["TIDE", "REEF", "SHELL", "CORAL", "WHALE", "SEAL", "CRAB",
                  "BAY", "DUNE", "PIER", "FISH", "OCEAN", "SURF", "KELP", "OAR",
                  "SHORE", "SAIL", "MAST", "HARBOR", "ANCHOR", "LAGOON",
                  "OYSTER", "SQUID", "BOAT", "SHARK", "MARSH", "BEACH"],
    },
    "home": {
        "titles": ["Front Porch", "Reading Chair", "Lamp Light",
                   "Hall Mirror", "Quiet Hearth", "Key Drawer"],
        "words": ["DOOR", "WINDOW", "ROOF", "STAIRS", "CHAIR", "TABLE", "LAMP",
                  "RUG", "BED", "SOFA", "DESK", "CLOCK", "SHELF", "PORCH",
                  "HALL", "COUCH", "PILLOW", "CANDLE", "MIRROR", "HEARTH",
                  "FRAME", "CARPET", "KEY", "HOUSE"],
    },
    "animals": {
        "titles": ["Barnyard", "Otter Bend", "Owl Tree",
                   "Meadow Friends", "Hare Path", "Zoo Morning"],
        "words": ["FOX", "OWL", "DEER", "HARE", "BEAR", "FROG", "MOTH", "ANT",
                  "SWAN", "DUCK", "GOOSE", "HORSE", "SHEEP", "GOAT", "LION",
                  "TIGER", "ZEBRA", "CAT", "DOG", "COW", "PIG", "HEN", "MOUSE",
                  "WOLF", "OTTER", "RABBIT", "TURTLE", "PANDA", "KOALA",
                  "CAMEL", "EAGLE"],
    },
    "stars": {
        "titles": ["Comet Trail", "Rocket Night", "Orbit Dawn",
                   "Galaxy Shelf", "Planet Hour", "Dusk Watch"],
        "words": ["COMET", "PLANET", "ORBIT", "SPACE", "NIGHT", "DAWN", "DUSK",
                  "GALAXY", "ROCKET", "SKY", "MARS", "NOVA"],
    },
}

# Offensive terms that must never appear as a straight reading on any board.
# Matching is exact per reading, which covers every substring of length 3..6
# in all eight directions. Kept deliberately broad.
BLOCKED = {
    "ASS", "ARSE", "BUTT", "BITCH", "BOOB", "COCK", "CUNT", "CUM", "DAMN",
    "DICK", "DYKE", "FAG", "FUCK", "GAY", "HELL", "JEW", "KIKE", "NAZI",
    "NIGGA", "NIGGER", "PEE", "PENIS", "PISS", "POOP", "PORN", "PUSSY", "RAPE",
    "SEX", "SHIT", "SLUT", "SPIC", "TITS", "TWAT", "VAGINA", "WANK", "WHORE",
    "CHINK", "RETARD",
}

# The words already used by the six original boards (kept out of new boards
# to keep the set varied).
ORIGINAL_WORDS = {"SUN", "SAND", "WAVE", "MOON", "STAR", "GLOW", "TREE", "LEAF",
                  "MOSS", "TEA", "CUP", "WARM", "SEED", "ROOT", "BIRD", "PATH",
                  "RAIN", "WIND"}


def straight(a: int, b: int) -> list:
    """Cells from a to b when they lie on one straight line, else []."""
    if a == b or not (0 <= a < CELLS and 0 <= b < CELLS):
        return []
    ra, ca = divmod(a, SIZE)
    rb, cb = divmod(b, SIZE)
    if ra != rb and ca != cb and abs(ra - rb) != abs(ca - cb):
        return []
    dr = (rb > ra) - (rb < ra)
    dc = (cb > ca) - (cb < ca)
    steps = max(abs(ra - rb), abs(ca - cb))
    return [(ra + k * dr) * SIZE + (ca + k * dc) for k in range(steps + 1)]


def reading(letters: str, path: list) -> str:
    return "".join(letters[p] for p in path)


def matches(letters: str, word: str) -> list:
    """Ordered (a, b) pairs whose straight reading equals word (rules.match_paths)."""
    out = []
    for a in range(CELLS):
        for b in range(CELLS):
            path = straight(a, b)
            if path and reading(letters, path) == word:
                out.append((a, b))
    return out


def blocked_reading(letters: str):
    for a in range(CELLS):
        for b in range(CELLS):
            path = straight(a, b)
            if 3 <= len(path) <= 6 and reading(letters, path) in BLOCKED:
                return reading(letters, path)
    return None


def place(grid: list, word: str, directions: list, crossing: bool, rng: random.Random):
    options = []
    for start in range(CELLS):
        r, c = divmod(start, SIZE)
        for dr, dc in directions:
            cells = []
            ok = True
            for k, ch in enumerate(word):
                rr, cc = r + k * dr, c + k * dc
                if not (0 <= rr < SIZE and 0 <= cc < SIZE):
                    ok = False
                    break
                idx = rr * SIZE + cc
                if grid[idx] is not None and not (crossing and grid[idx] == ch):
                    ok = False
                    break
                cells.append(idx)
            if ok:
                options.append(cells)
    return rng.choice(options) if options else None


# Word sets already on a board: two boards never share the same three words (QA L3).
USED_SETS: set = set()


def build(index: int, rng: random.Random, usage: dict) -> dict:
    tier = tier_of(index)
    k = index - ORIGINAL
    theme = THEME_ORDER[k % len(THEME_ORDER)]
    name = THEMES[theme]["titles"][k // len(THEME_ORDER)]
    pool = THEMES[theme]["words"]
    for attempt in range(6000):
        limit = 2 if attempt < 3000 else 3  # QA L10: a word is on at most 3 boards
        chosen = []
        for _ in range(3):
            length = rng.choice(TIER_LENGTHS[tier])
            options = [w for w in pool if len(w) == length and w not in chosen
                       and w not in ORIGINAL_WORDS and usage.get(w, 0) < limit]
            if not options:
                break
            chosen.append(rng.choice(options))
        if len(chosen) < 3 or frozenset(chosen) in USED_SETS:
            continue
        grid = [None] * CELLS
        placed = True
        for word in chosen:
            cells = place(grid, word, TIER_DIRECTIONS[tier], TIER_CROSSING[tier], rng)
            if cells is None:
                placed = False
                break
            for idx, ch in zip(cells, word):
                grid[idx] = ch
        if not placed:
            continue
        letters = "".join(ch if ch is not None else rng.choice(ALPHA) for ch in grid)
        if any(len(matches(letters, w)) != 1 for w in chosen):
            continue
        if blocked_reading(letters) is not None:
            continue
        for w in chosen:
            usage[w] = usage.get(w, 0) + 1
        USED_SETS.add(frozenset(chosen))
        return {"name": name, "theme": theme, "letters": letters, "words": chosen}
    raise SystemExit("could not build board %d (%s)" % (index + 1, theme))


def grid_variants(letters: str) -> list:
    g = [[letters[r * SIZE + c] for c in range(SIZE)] for r in range(SIZE)]
    out = []
    for _ in range(4):
        out.append(g)
        out.append([row[::-1] for row in g])
        g = [list(row) for row in zip(*g[::-1])]
    return ["".join("".join(row) for row in v) for v in out]


def canonical(letters: str, words: list) -> tuple:
    return (min(grid_variants(letters)), tuple(sorted(words)))


def repair_filler(fx: dict) -> dict:
    """Changes one filler letter (never a target cell) per offensive reading.

    Only the original boards need this: their filler letters were written
    before the blocklist existed. Words and reference paths stay unchanged.
    """
    letters = fx["letters"]
    target_cells = {p for path in fx["paths"] for p in path}
    while True:
        bad = None
        for a in range(CELLS):
            for b in range(CELLS):
                path = straight(a, b)
                if 3 <= len(path) <= 6 and reading(letters, path) in BLOCKED:
                    bad = path
                    break
            if bad:
                break
        if bad is None:
            break
        cell = next(p for p in bad if p not in target_cells)
        for ch in ALPHA:
            trial = letters[:cell] + ch + letters[cell + 1:]
            if blocked_reading(trial) is None and all(
                    len(matches(trial, w)) == 1 for w in fx["words"]):
                letters = trial
                break
        else:
            raise SystemExit("cannot repair filler in " + fx["name"])
    return dict(fx, letters=letters)


def read_original() -> list:
    text = FACTORY.read_text(encoding="utf-8")
    # Reads both the original one-line array and the generated one-entry-per-line form,
    # so the generator can be re-run on its own output. Originals are found by their
    # words, not by position, because the breather order moves boards around.
    match = re.search(r"^const FIXTURES:Array=(\[.*?^\])", text, re.M | re.S)
    if not match:
        raise SystemExit("FIXTURES constant not found in " + str(FACTORY))
    fixtures = json.loads(match.group(1))
    originals = [fx for fx in fixtures if set(fx["words"]) <= ORIGINAL_WORDS]
    if len(originals) != ORIGINAL:
        raise SystemExit("expected %d original boards in the factory" % ORIGINAL)
    return [repair_filler(fx) for fx in originals]


def board_score(fx: dict) -> int:
    """Difficulty of one board, read from its reference paths (no search).

    Per word: direction (across 1, down 2, diagonal 3), +2 when the word reads
    backwards (leftwards or upwards), and 6 minus its length. Then one point for
    each cell that two words share (a crossing).
    """
    total = 0
    for word, path in zip(fx["words"], fx["paths"]):
        row_step = path[-1] // SIZE - path[0] // SIZE
        col_step = path[-1] % SIZE - path[0] % SIZE
        if row_step == 0:
            direction = 1
        elif col_step == 0:
            direction = 2
        else:
            direction = 3
        backwards = col_step < 0 or (col_step == 0 and row_step < 0)
        total += direction + (2 if backwards else 0) + (6 - len(word))
    for i, first in enumerate(fx["paths"]):
        for second in fx["paths"][i + 1:]:
            total += len(set(first) & set(second))
    return total


def breather_order(fixtures: list) -> list:
    """Pure reorder of the sixty boards into a sawtooth with a breather every nine.

    Tier bands keep their boards and their order (1-20, 21-40, 41-60, see tier_of).
    Inside a band the boards are sorted by (score, name) and cut into segments,
    each ending at a breather slot. In a segment the easiest board opens it, the
    second-easiest sits at the slot (the breather), and the rest rise in order.
    The breather is therefore below the boards before it and the board after it.
    """
    if len(fixtures) != TOTAL:
        raise ValueError("breather_order needs %d boards" % TOTAL)
    out = [None] * TOTAL
    for tier in (1, 2, 3):
        positions = [i for i in range(TOTAL) if tier_of(i) == tier]
        pool = sorted((fixtures[i] for i in positions),
                      key=lambda fx: (board_score(fx), fx["name"]))
        segments, current = [], []
        for p in positions:
            current.append(p)
            if p + 1 in BREATHER_AT:
                segments.append(current)
                current = []
        if current:
            segments.append(current)
        taken = 0
        for seg in segments:
            boards = pool[taken:taken + len(seg)]
            taken += len(seg)
            if seg[-1] + 1 in BREATHER_AT and len(seg) >= 3:
                out[seg[0]] = boards[0]
                out[seg[-1]] = boards[1]
                for p, fx in zip(seg[1:-1], boards[2:]):
                    out[p] = fx
            else:
                for p, fx in zip(seg, boards):
                    out[p] = fx
    return out


def breather_problems(fixtures: list) -> list:
    """Checks the ordered boards: board 1 is among the 3 easiest of its tier band
    (the bands stay in order, so the comparison is within band 1), and each
    breather slot scores below the mean of the four boards before it and below
    the board after it (compared as 4 * score < sum)."""
    scores = [board_score(fx) for fx in fixtures]
    problems = []
    band_one = scores[:20]
    if band_one[0] > sorted(band_one)[2]:
        problems.append("board 1 is not among the 3 easiest of band 1 (score %d)" % scores[0])
    for number in BREATHER_AT:
        b = number - 1
        before = sum(scores[b - 4:b])
        if not (4 * scores[b] < before and scores[b] < scores[b + 1]):
            problems.append("board %d is not a breather (score %d)" % (number, scores[b]))
    return problems


def to_fixture(board: dict) -> dict:
    paths = []
    for word in board["words"]:
        a, b = matches(board["letters"], word)[0]
        paths.append(straight(a, b))
    return {"name": board["name"], "size": SIZE, "letters": board["letters"],
            "words": list(board["words"]), "paths": paths}


def verify(fixtures: list) -> list:
    problems = []
    names = set()
    seen = {}
    word_sets = {}
    for index, fx in enumerate(fixtures):
        label = "level %d %s" % (index + 1, fx["name"])
        letters, words = fx["letters"], fx["words"]
        if len(letters) != CELLS or not set(letters) <= set(ALPHA):
            problems.append(label + ": letters must be 36 A-Z")
        if len(words) != 3 or len(set(words)) != 3:
            problems.append(label + ": needs three distinct words")
        for w, path in zip(words, fx["paths"]):
            if not (3 <= len(w) <= 6) or not set(w) <= set(ALPHA):
                problems.append(label + ": bad word " + w)
            found = matches(letters, w)
            if len(found) != 1:
                problems.append("%s: %s matches %d times" % (label, w, len(found)))
            if w in BLOCKED:
                problems.append(label + ": blocked target " + w)
            if not path or reading(letters, path) != w:
                problems.append("%s: reference path does not spell %s" % (label, w))
        bad = blocked_reading(letters)
        if bad:
            problems.append("%s: offensive straight reading %s" % (label, bad))
        if fx["name"] in names:
            problems.append(label + ": duplicate name")
        names.add(fx["name"])
        word_key = frozenset(words)
        if word_key in word_sets:
            problems.append("%s: same three words as level %d" % (label, word_sets[word_key] + 1))
        word_sets[word_key] = index
        key = canonical(letters, words)
        if key in seen:
            problems.append("%s: same board as level %d" % (label, seen[key] + 1))
        seen[key] = index
    return problems


def render(fixtures: list) -> str:
    lines = ["const FIXTURES:Array=["]
    entries = [json.dumps(fx, separators=(",", ":"), ensure_ascii=False)
               for fx in fixtures]
    lines.append(",\n".join(entries))
    lines.append("]")
    return "\n".join(lines)


def factory_source(fixtures: list) -> str:
    return (
        "extends RefCounted\n"
        "## Sixty original filled 6x6 letter search grids with three independently\n"
        "## placed words apiece. Coordinates only assist deterministic tests.\n"
        "## Generated and verified by tools/levelgen/word-search-shores.py.\n"
        "const COUNT:int=%d\n" % len(fixtures)
        + render(fixtures) + "\n"
        "static func make(index:int)->Dictionary:\n"
        "    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]\n"
        "    return {\"name\":x[\"name\"],\"size\":6,\"letters\":x[\"letters\"],\"words\":x[\"words\"].duplicate()}\n"
        "static func reference_solution(_index:int)->Array:\n"
        "    return [1,1,1]\n"
        "static func reference_paths(index:int)->Array:\n"
        "    return FIXTURES[clampi(index,0,COUNT-1)][\"paths\"].duplicate(true)\n"
    )


def main() -> int:
    rng = random.Random(SEED)
    usage: dict = {}
    fixtures = read_original()
    for fx in fixtures:
        USED_SETS.add(frozenset(fx["words"]))
    if len(fixtures) != ORIGINAL:
        raise SystemExit("expected %d original boards" % ORIGINAL)
    for index in range(ORIGINAL, TOTAL):
        board = build(index, rng, usage)
        fixtures.append(to_fixture(board))
    fixtures = breather_order(fixtures)
    problems = verify(fixtures) + breather_problems(fixtures)
    for index, fx in enumerate(fixtures):
        print("%2d %-18s score %3d  %s" % (index + 1, fx["name"], board_score(fx),
                                           " ".join(fx["words"])))
    print("")
    print("levels=%d problems=%d" % (len(fixtures), len(problems)))
    for problem in problems:
        print("PROBLEM: " + problem)
    if problems:
        return 1
    if "--write" in sys.argv:
        FACTORY.write_text(factory_source(fixtures), encoding="utf-8")
        print("wrote " + str(FACTORY))
    else:
        print(render(fixtures))
    return 0


if __name__ == "__main__":
    sys.exit(main())
