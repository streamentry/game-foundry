#!/usr/bin/env python3
"""Generate and verify the Word Search Shores boards (levels 1..180).

Stdlib only and deterministic (fixed seed). Boards are drawn in order, so each
board's idea tags (ideas_of, mirrored in scripts/level_plan.gd) follow INTRO:
an idea first appears on its intro board and never before. Board 1 uses only
the core rule (across). Breathers sit at 9, 18, ..., 180 (board_score() is the
difficulty proxy used by tests/test_breathers.gd). Outputs:

  python3 tools/levelgen/word-search-shores.py          -> summary + constant
  python3 tools/levelgen/word-search-shores.py --write  -> also rewrites the factory

Model (matches games/word-search-shores/scripts/rules.gd):
  * the board is a 6x6 grid; a target word is found by tapping the two ends
    of a straight segment (any of the eight directions), in either order;
  * match_paths(word) counts ordered cell pairs (a, b) whose straight reading
    from a to b equals the word. Each target must have exactly one.

Checks (fatal on failure):
  * every board has 36 letters A-Z and three distinct words of 3..6 letters;
  * each word has exactly one ordered straight-line match in the grid;
  * no straight reading of 3..6 letters, in any direction, is on the blocklist;
  * the reference path for each word starts and ends on its match;
  * no word is used on more than three boards;
  * no two boards are the same under the eight grid symmetries, or share the
    same three words; level names are unique;
  * the idea schedule: each idea first appears on its intro board, the gap
    between intro boards is at most 12, and the last intro is at board >= N-12;
  * breather boards score below the mean of the four boards before them and
    below the board after (the last board has no successor); board 1 is among
    the three easiest of boards 1-20 by board_score().
"""
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "word-search-shores" / "scripts" / "level_factory.gd"

SEED = 20261129
SIZE = 6
CELLS = SIZE * SIZE
TOTAL = 180
MAX_USES = 3
GAP_LIMIT = 12
BREATHER_AT = tuple(range(9, TOTAL + 1, 9))
BREATHERS = set(BREATHER_AT)
BAND_ONE = 20
ATTEMPTS = 20000
ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
CORNERS = {0, SIZE - 1, CELLS - SIZE, CELLS - 1}
CENTRE = {14, 15, 20, 21}

# Idea schedule (L5 introduce, G6 keep arriving). Board number -> the idea it
# introduces. Gaps are 1, then 11 each, and the last intro is board 168 (>= N - 12).
# Down comes at board 2 so that boards 2-8 can score above the breathers (see
# draw_board); the breathers themselves use only ideas already introduced.
INTRO = {
    1: "across", 2: "down", 13: "len4", 24: "left", 35: "cross", 46: "up",
    57: "diag_se", 68: "len5", 79: "edge", 90: "centre", 101: "diag_ne",
    112: "corner", 123: "len6", 134: "diag_sw", 145: "cross_end", 156: "diag_nw",
    168: "cross2",
}
IDEA_ORDER = ["across", "down", "diag_se", "left", "up", "diag_ne", "diag_sw",
              "diag_nw", "len4", "len5", "len6", "cross", "cross_end", "cross2",
              "edge", "centre", "corner"]

DIRECTION_TAGS = {(0, 1): "across", (1, 0): "down", (1, 1): "diag_se",
                  (0, -1): "left", (-1, 0): "up", (-1, 1): "diag_ne",
                  (1, -1): "diag_sw", (-1, -1): "diag_nw"}
TAG_DIRECTION = {tag: vec for vec, tag in DIRECTION_TAGS.items()}
LENGTH_TAGS = {4: "len4", 5: "len5", 6: "len6"}

THEME_ORDER = ["kitchen", "garden", "weather", "travel", "music",
               "sea", "home", "animals", "stars"]

# Curated common words only, grouped by length. Each word is A-Z and everyday.
THEMES = {
    "kitchen": {
        "titles": ["Pantry Shelf", "Warm Oven", "Supper Table", "Kettle Corner",
                   "Saucepan Row", "Bread Basket", "Spice Drawer", "Morning Toast",
                   "Lemon Grove", "Flour Dust", "Copper Pot", "Tea Towel",
                   "Jam Jar Lane", "Cutting Board", "Honey Dish", "Dinner Bell",
                   "Pepper Mill", "Milk Round", "Apple Crate", "Rolling Pin"],
        3: ["EGG", "JAM", "PIE", "POT", "PAN", "OIL", "RYE", "BUN", "MUG", "TEA"],
        4: ["SOUP", "RICE", "CAKE", "PEAR", "PLUM", "LIME", "KALE", "DILL", "MILK", "BEAN"],
        5: ["BREAD", "SPOON", "PLATE", "KNIFE", "GRAPE", "PEACH", "LEMON", "MELON",
            "APPLE", "HONEY"],
        6: ["BUTTER", "PEPPER", "CHEESE", "KETTLE", "MUFFIN", "PASTRY", "BASKET"],
    },
    "garden": {
        "titles": ["Potting Bench", "Clover Patch", "Hedge Lane", "Honey Hive",
                   "Tulip Border", "Spade and Hose", "Rose Arbor", "Fern Gully",
                   "Mint Row", "Seed Tray", "Rain Barrel", "Compost Heap",
                   "Garden Gate", "Herb Garden", "Pond Edge", "Orchard Path",
                   "Blossom Walk", "Lawn Edge", "Daisy Field", "Ivy Wall"],
        3: ["BEE", "HOE", "BUD", "OAK", "FIR", "IVY", "ELM"],
        4: ["ROSE", "FERN", "SOIL", "HIVE", "HOSE", "RAKE", "MINT", "BUSH", "SEED"],
        5: ["GRASS", "FENCE", "TULIP", "DAISY", "BERRY", "SPADE", "BLOOM", "BASIL",
            "THYME", "PATIO"],
        6: ["CLOVER", "ORCHID", "PETALS", "BORDER", "FLOWER", "GARDEN"],
    },
    "weather": {
        "titles": ["Cloud Watch", "Frost Morning", "Breezy Hill", "Storm Front",
                   "Foggy Pier", "Thaw Week", "Sunny Spell", "Hail Shower",
                   "Mist Valley", "Warm Front", "Gusty Noon", "Chill Factor",
                   "Freezing Dawn", "Rainy Lane", "Windy Cliff", "Summer Heat",
                   "Snow Globe", "Sleet Street", "Flood Plain", "Clear Sky"],
        3: ["FOG", "ICE", "SUN", "WET", "DEW", "RAY"],
        4: ["SNOW", "HAIL", "MIST", "GUST", "THAW", "HEAT", "COLD", "RAIN"],
        5: ["CLOUD", "STORM", "SLEET", "FLOOD", "CHILL", "SUNNY", "WINDY", "RAINY"],
        6: ["BREEZE", "SHOWER", "FREEZE", "FLURRY", "SUNSET"],
    },
    "travel": {
        "titles": ["Station Platform", "Ticket Gate", "Road Trip", "Hotel Lobby",
                   "Tram Stop", "Harbor Ferry", "Coach Park", "Map Corner",
                   "Bridge Walk", "Cabin Berth", "Taxi Rank", "Bus Shelter",
                   "Airport Hall", "Passport Desk", "Scenic Route", "Camp Site",
                   "Trail Head", "Holiday Bag", "Pier Ticket", "Tour Guide"],
        3: ["CAR", "BUS", "MAP", "BAG", "CAB", "RUN"],
        4: ["TRIP", "TOUR", "GATE", "ROAD", "PORT", "STOP", "RIDE", "CAMP", "VIEW", "TRAM"],
        5: ["TRAIN", "PLANE", "HOTEL", "FERRY", "ROUTE", "COACH"],
        6: ["TICKET", "BRIDGE", "TRAVEL", "HARBOR", "CABINS"],
    },
    "music": {
        "titles": ["Drum Circle", "Piano Room", "Choir Loft", "Brass Band",
                   "Violin Hall", "Sound Check", "Tune Up", "Concert Night",
                   "Harp Corner", "Song Sheet", "Flute Hall", "Bass Line",
                   "Melody Lane", "Rhythm Club", "Stage Left", "Opera House",
                   "Cello Room", "Music Box", "Band Practice", "Note Pad"],
        3: ["SAX", "BOW", "KEY", "BAR"],
        4: ["DRUM", "SONG", "HARP", "TUNE", "BAND", "BEAT", "NOTE", "SING", "HORN", "BASS"],
        5: ["FLUTE", "CHORD", "VOICE", "CELLO", "LYRIC", "STAGE", "TEMPO", "CHOIR",
            "PIANO", "MUSIC"],
        6: ["STRING", "VIOLIN", "MELODY", "RHYTHM"],
    },
    "sea": {
        "titles": ["Coral Cove", "Tide Pool", "Lagoon Walk", "Harbor Light",
                   "Pier End", "Sailing Day", "Reef Edge", "Shell Beach",
                   "Oyster Bay", "Kelp Forest", "Dune Path", "Surf Line",
                   "Anchor Watch", "Marsh Trail", "Whale Watch", "Shark Bay",
                   "Sail Away", "Crab Shore", "Fishing Dock", "Sea Breeze"],
        3: ["BAY", "SEA", "OAR", "EEL"],
        4: ["TIDE", "REEF", "SEAL", "CRAB", "DUNE", "PIER", "FISH", "KELP", "SAIL",
            "MAST", "SURF", "BOAT"],
        5: ["SHELL", "CORAL", "WHALE", "SHARK", "OCEAN", "BEACH", "MARSH", "SQUID"],
        6: ["HARBOR", "ANCHOR", "LAGOON", "OYSTER", "SAILOR"],
    },
    "home": {
        "titles": ["Front Porch", "Reading Chair", "Lamp Light", "Hall Mirror",
                   "Quiet Hearth", "Key Drawer", "Sofa Corner", "Bed Linen",
                   "Shelf Top", "Clock Room", "Rug Day", "Desk Lamp", "Stairway",
                   "Pillow Talk", "Candle Shelf", "Carpet Hour", "Roof Garden",
                   "Door Chime", "Window Seat", "Table Set"],
        3: ["BED", "RUG", "KEY", "DEN"],
        4: ["DOOR", "ROOF", "LAMP", "SOFA", "DESK", "HALL", "BATH"],
        5: ["CHAIR", "TABLE", "SHELF", "CLOCK", "PORCH", "COUCH"],
        6: ["WINDOW", "PILLOW", "CANDLE", "MIRROR", "CARPET", "STAIRS", "HEARTH"],
    },
    "animals": {
        "titles": ["Barnyard", "Otter Bend", "Owl Tree", "Meadow Friends",
                   "Hare Path", "Zoo Morning", "Fox Trail", "Duck Pond", "Goat Hill",
                   "Wolf Ridge", "Tiger Walk", "Panda Grove", "Koala Bough",
                   "Camel Dune", "Eagle Rock", "Sheep Field", "Turtle Bay",
                   "Badger Lane", "Salmon Run", "Lion Plain"],
        3: ["FOX", "OWL", "ANT", "COW", "PIG", "HEN", "CAT", "DOG"],
        4: ["DEER", "HARE", "BEAR", "FROG", "MOTH", "SWAN", "DUCK", "GOAT", "LION", "WOLF"],
        5: ["HORSE", "SHEEP", "TIGER", "ZEBRA", "OTTER", "PANDA", "KOALA", "CAMEL",
            "EAGLE", "MOUSE"],
        6: ["RABBIT", "TURTLE", "PARROT", "WALRUS", "SALMON", "BADGER"],
    },
    "stars": {
        "titles": ["Comet Trail", "Rocket Night", "Orbit Dawn", "Galaxy Shelf",
                   "Planet Hour", "Dusk Watch", "Nova Glow", "Solar Night",
                   "Moon Walk", "Star Field", "Space Cove", "Mars Base",
                   "Nebula Drift", "Lunar Path", "Sky Lamp", "Dawn Ring",
                   "Night Sky", "Orbit Lane", "Sun Dial", "Star Map"],
        3: ["SKY", "SUN", "ORB", "ARC"],
        4: ["MARS", "NOVA", "DUSK", "DAWN", "MOON", "STAR"],
        5: ["COMET", "ORBIT", "NIGHT", "SPACE", "SOLAR", "LUNAR"],
        6: ["PLANET", "ROCKET", "GALAXY", "NEBULA"],
    },
}
ALL_WORDS = {n: sorted({w for data in THEMES.values() for w in data.get(n, [])})
             for n in (3, 4, 5, 6)}

# Offensive terms that must never appear as a straight reading on any board.
BLOCKED = {
    "ASS", "ARSE", "BUTT", "BITCH", "BOOB", "COCK", "CUNT", "CUM", "DAMN",
    "DICK", "DYKE", "FAG", "FUCK", "GAY", "HELL", "JEW", "KIKE", "NAZI",
    "NIGGA", "NIGGER", "PEE", "PENIS", "PISS", "POOP", "PORN", "PUSSY", "RAPE",
    "SEX", "SHIT", "SLUT", "SPIC", "TITS", "TWAT", "VAGINA", "WANK", "WHORE",
    "CHINK", "RETARD",
}

USED_SETS: set = set()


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


SEGMENTS: dict = {}
for _a in range(CELLS):
    for _b in range(CELLS):
        _path = straight(_a, _b)
        if 3 <= len(_path) <= 6:
            SEGMENTS.setdefault(len(_path), []).append((_a, _b, _path))
ALL_SEGMENTS = [seg for group in SEGMENTS.values() for seg in group]


def reading(letters: str, path: list) -> str:
    return "".join(letters[p] for p in path)


def matches(letters: str, word: str) -> list:
    """Ordered (a, b) pairs whose straight reading equals word (rules.match_paths)."""
    return [(a, b) for a, b, path in SEGMENTS.get(len(word), [])
            if reading(letters, path) == word]


def blocked_reading(letters: str):
    for _, _, path in ALL_SEGMENTS:
        text = reading(letters, path)
        if text in BLOCKED:
            return text
    return None


def ideas_of(letters: str, words: list) -> set:
    """Idea tags a board uses, read from its board data (mirrors level_plan.gd)."""
    tags: set = set()
    paths = []
    for word in words:
        found = matches(letters, word)
        if len(found) != 1:
            raise ValueError("%s matches %d times" % (word, len(found)))
        a, b = found[0]
        path = straight(a, b)
        paths.append(path)
        ra, ca = divmod(a, SIZE)
        rb, cb = divmod(b, SIZE)
        tags.add(DIRECTION_TAGS[((rb > ra) - (rb < ra), (cb > ca) - (cb < ca))])
        if len(word) in LENGTH_TAGS:
            tags.add(LENGTH_TAGS[len(word)])
        if all(p // SIZE in (0, SIZE - 1) or p % SIZE in (0, SIZE - 1) for p in path):
            tags.add("edge")
        if path[0] in CORNERS or path[-1] in CORNERS:
            tags.add("corner")
        if CENTRE.intersection(path):
            tags.add("centre")
    crossings = 0
    for i, first in enumerate(paths):
        for second in paths[i + 1:]:
            shared = set(first) & set(second)
            if shared:
                crossings += 1
                tags.add("cross")
                if shared & {first[0], first[-1], second[0], second[-1]}:
                    tags.add("cross_end")
    if crossings >= 2:
        tags.add("cross2")
    return tags


def introduced_by(number: int) -> set:
    return {"across"} | {tag for board, tag in INTRO.items() if board <= number}


def place_word(grid: list, word: str, vec: tuple, crossing: bool, rng: random.Random):
    dr, dc = vec
    options = []
    for start in range(CELLS):
        r, c = divmod(start, SIZE)
        cells = []
        for k, ch in enumerate(word):
            rr, cc = r + k * dr, c + k * dc
            if not (0 <= rr < SIZE and 0 <= cc < SIZE):
                break
            idx = rr * SIZE + cc
            if grid[idx] is not None and not (crossing and grid[idx] == ch):
                break
            cells.append(idx)
        else:
            options.append(cells)
    return rng.choice(options) if options else None


def word_pool(theme: str, length: int, chosen: list, usage: dict) -> list:
    def open_words(words):
        return [w for w in words if w not in chosen and usage.get(w, 0) < MAX_USES]
    options = open_words(THEMES[theme].get(length, []))
    if not options:
        options = open_words(ALL_WORDS.get(length, []))
    return options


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


def to_fixture(name: str, letters: str, words: list) -> dict:
    paths = []
    for word in words:
        a, b = matches(letters, word)[0]
        paths.append(straight(a, b))
    return {"name": name, "size": SIZE, "letters": letters,
            "words": list(words), "paths": paths}


def score_floor(number: int) -> int:
    """Minimum board_score() for a non-breather board (the breather rule's lift).

    Boards 2-90 need a direction word beyond across (score 13 or more), so the
    across-only breathers (score 12) sit below the boards around them.
    """
    if number == 1:
        return 0
    return 13 if number <= 90 else 6


def draw_board(number: int, rng: random.Random, usage: dict, seen: set,
               prev_scores: list, must_exceed, ceiling=None):
    """Draws board `number` that fits its idea set and difficulty rules."""
    allowed = introduced_by(number)
    required = {INTRO[number]} if number in INTRO else set()
    breather = number in BREATHERS
    lengths = [3] + [n for n, tag in LENGTH_TAGS.items() if tag in allowed]
    dir_tags = [tag for tag in DIRECTION_TAGS.values() if tag in allowed]
    crossing = "cross" in allowed and not breather
    theme = THEME_ORDER[(number - 1) % len(THEME_ORDER)]
    titles = THEMES[theme]["titles"]
    name = titles[((number - 1) // len(THEME_ORDER)) % len(titles)]   # fresh numbers wrap
    for attempt in range(ATTEMPTS):
        if breather:
            top = max(lengths)
            # Mostly the longest allowed words (easiest); some attempts use
            # three-letter words, which always fit the no-edge, no-centre rule.
            word_lengths = [top] * 3 if attempt % 4 else [3, 3, 3]
            word_dirs = [TAG_DIRECTION["across"]] * 3
            for tag in required:
                if tag in TAG_DIRECTION:
                    word_dirs[0] = TAG_DIRECTION[tag]
        else:
            # Three-letter words are scarce (each may be used on three boards), so
            # from board 13 on words are drawn from the longer allowed lengths more
            # often (half the time to board 90, then four times in five).
            longer = lengths[1:]
            bias = 0.8 if number > 90 else 0.5
            word_lengths = [rng.choice(longer) if longer and number > 12 and rng.random() < bias
                            else rng.choice(lengths) for _ in range(3)]
            word_dirs = [TAG_DIRECTION[rng.choice(dir_tags)] for _ in range(3)]
        chosen: list = []
        for length in word_lengths:
            options = word_pool(theme, length, chosen, usage)
            if not options:
                break
            chosen.append(rng.choice(options))
        if len(chosen) < 3 or frozenset(chosen) in USED_SETS:
            continue
        grid: list = [None] * CELLS
        placed = True
        for word, vec in zip(chosen, word_dirs):
            cells = place_word(grid, word, vec, crossing, rng)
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
        tags = ideas_of(letters, chosen)
        if not tags <= allowed or tags - seen != required:
            continue
        fx = to_fixture(name, letters, chosen)
        score = board_score(fx)
        if breather:
            if len(prev_scores) >= 4 and 4 * score >= sum(prev_scores[-4:]):
                continue
        else:
            if score < score_floor(number):
                continue
            if must_exceed is not None and score <= must_exceed:
                continue
            if ceiling is not None and score > ceiling:
                continue
        return fx, tags, score
    raise SystemExit("could not draw board %d (%s)" % (number, theme))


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


def verify(fixtures: list) -> list:
    problems = []
    names = set()
    seen = {}
    word_sets = {}
    uses: dict = {}
    for n, data in THEMES.items():
        if len(data["titles"]) * len(THEME_ORDER) < TOTAL:
            problems.append("theme %s has too few titles" % n)
        for length in (3, 4, 5, 6):
            for w in data.get(length, []):
                if len(w) != length or not w.isalpha() or not w.isupper():
                    problems.append("pool word %s is not an upper-case %d-letter word" % (w, length))
    for index, fx in enumerate(fixtures):
        label = "board %d %s" % (index + 1, fx["name"])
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
            uses[w] = uses.get(w, 0) + 1
        bad = blocked_reading(letters)
        if bad:
            problems.append("%s: offensive straight reading %s" % (label, bad))
        if fx["name"] in names:
            problems.append(label + ": duplicate name")
        names.add(fx["name"])
        word_key = frozenset(words)
        if word_key in word_sets:
            problems.append("%s: same three words as board %d" % (label, word_sets[word_key] + 1))
        word_sets[word_key] = index
        key = canonical(letters, words)
        if key in seen:
            problems.append("%s: same board as board %d" % (label, seen[key] + 1))
        seen[key] = index
    for w, count in uses.items():
        if count > MAX_USES:
            problems.append("%s is used on %d boards (limit %d)" % (w, count, MAX_USES))
    return problems


def breather_problems(fixtures: list) -> list:
    """Band-one and breather checks, on board_score() (see the module docstring)."""
    scores = [board_score(fx) for fx in fixtures]
    problems = []
    band_one = sorted(scores[:BAND_ONE])
    if scores[0] > band_one[2]:
        problems.append("board 1 is not among the 3 easiest of boards 1-%d (score %d)"
                        % (BAND_ONE, scores[0]))
    for number in BREATHER_AT:
        b = number - 1
        before = sum(scores[b - 4:b])
        if not (4 * scores[b] < before):
            problems.append("board %d is not below the mean of the four before it (score %d)"
                            % (number, scores[b]))
        if b + 1 < len(scores) and not scores[b] < scores[b + 1]:
            problems.append("board %d is not below the board after it" % number)
    return problems


def plan_problems(fixtures: list) -> list:
    """The idea schedule: each idea first appears on its intro board (checks L5, G6)."""
    problems = []
    seen: set = set()
    intro_boards = []
    for number, fx in enumerate(fixtures, start=1):
        tags = ideas_of(fx["letters"], fx["words"])
        fresh = tags - seen
        expected = {INTRO[number]} if number in INTRO else set()
        if fresh != expected:
            problems.append("board %d introduces %s, schedule says %s"
                            % (number, sorted(fresh), sorted(expected)))
        if fresh:
            intro_boards.append(number)
        seen |= tags
    if set(seen) != set(IDEA_ORDER):
        problems.append("ideas used %s differ from IDEA_ORDER" % sorted(set(seen) ^ set(IDEA_ORDER)))
    previous = 0
    for number in intro_boards:
        if number - previous > GAP_LIMIT:
            problems.append("gap of %d boards before board %d" % (number - previous, number))
        previous = number
    if TOTAL - previous > GAP_LIMIT:
        problems.append("last idea at board %d is before board %d" % (previous, TOTAL - GAP_LIMIT))
    return problems


def minutes(fx: dict) -> float:
    longest = max(len(w) for w in fx["words"])
    return 2.5 if longest <= 4 else (3.5 if longest == 5 else 4.5)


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
        "## %d filled 6x6 letter search grids with three independently placed\n"
        "## words apiece. Coordinates only assist deterministic tests.\n"
        "## Generated and verified by tools/levelgen/word-search-shores.py.\n"
        % len(fixtures)
        + "const COUNT:int=%d\n" % len(fixtures)
        + render(fixtures) + "\n"
        "static func make(index:int)->Dictionary:\n"
        "    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]\n"
        "    return {\"name\":x[\"name\"],\"size\":6,\"letters\":x[\"letters\"],\"words\":x[\"words\"].duplicate()}\n"
        "static func reference_solution(_index:int)->Array:\n"
        "    return [1,1,1]\n"
        "static func reference_paths(index:int)->Array:\n"
        "    return FIXTURES[clampi(index,0,COUNT-1)][\"paths\"].duplicate(true)\n"
    )


def spike_positions(scores: list) -> list:
    """0-based boards that are ramp spikes (QA L4): score > max(1.25 * next, next + 1),
    where next is the maximum score of the five boards after it."""
    found = []
    for z in range(len(scores) - 5):
        nxt = max(scores[z + 1:z + 6])
        if scores[z] > max(1.25 * nxt, nxt + 1):
            found.append(z)
    return found


def redraw_board(fixtures: list, z: int, usage: dict, seed: int):
    """Draws a new board for 0-based position z under the ramp ceiling from its next five
    boards. The number, name and idea introduction stay the same. Returns the new fixture
    or None. The caller updates usage and USED_SETS when it keeps the board."""
    number = z + 1
    scores = [board_score(fx) for fx in fixtures]
    nxt = max(scores[z + 1:z + 6])
    ceiling = max(1.25 * nxt, nxt + 1)
    seen: set = set()
    for fx in fixtures[:z]:
        seen |= ideas_of(fx["letters"], fx["words"])
    must_exceed = scores[z - 1] if (z >= 1 and number in BREATHERS) else None
    old_words = list(fixtures[z]["words"])
    for w in old_words:
        usage[w] -= 1
    USED_SETS.discard(frozenset(old_words))
    fx = None
    try:
        fx, _tags, _score = draw_board(number, random.Random(seed * 1000 + number), usage, seen,
                                       scores[:z], must_exceed, ceiling)
    except SystemExit:
        fx = None
    finally:
        for w in old_words:
            usage[w] += 1
        USED_SETS.add(frozenset(old_words))
    return fx


def repair_spikes(fixtures: list, usage: dict, tries: int = 40) -> None:
    """Replaces spike boards by redrawn boards (only when the spike count falls and every
    check still passes). Boards keep their number, name and idea introduction."""
    for _round in range(10):
        spikes = spike_positions([board_score(fx) for fx in fixtures])
        if not spikes:
            return
        for z in spikes:
            before = len(spike_positions([board_score(fx) for fx in fixtures]))
            for seed in range(tries):
                fx = redraw_board(fixtures, z, usage, seed)
                if fx is None:
                    continue
                trial = fixtures[:z] + [fx] + fixtures[z + 1:]
                if verify(trial) or breather_problems(trial) or plan_problems(trial):
                    continue
                if len(spike_positions([board_score(t) for t in trial])) >= before:
                    continue
                old_words = fixtures[z]["words"]
                for w in old_words:
                    usage[w] -= 1
                USED_SETS.discard(frozenset(old_words))
                for w in fx["words"]:
                    usage[w] = usage.get(w, 0) + 1
                USED_SETS.add(frozenset(fx["words"]))
                fixtures[z] = fx
                break


def main() -> int:
    rng = random.Random(SEED)
    usage: dict = {}
    seen: set = set()
    scores: list = []
    fixtures: list = []
    must_exceed = None
    for number in range(1, TOTAL + 1):
        fx, tags, score = draw_board(number, rng, usage, seen, scores, must_exceed)
        for w in fx["words"]:
            usage[w] = usage.get(w, 0) + 1
        USED_SETS.add(frozenset(fx["words"]))
        seen |= tags
        scores.append(score)
        fixtures.append(fx)
        must_exceed = score if number in BREATHERS else None
    repair_spikes(fixtures, usage)
    problems = verify(fixtures) + breather_problems(fixtures) + plan_problems(fixtures)
    if spike_positions([board_score(fx) for fx in fixtures]):
        problems.append("ramp spikes at boards %s" % [z + 1 for z in spike_positions([board_score(fx) for fx in fixtures])])
    total_minutes = 0.0
    for index, fx in enumerate(fixtures):
        total_minutes += minutes(fx)
        tags = sorted(ideas_of(fx["letters"], fx["words"]), key=IDEA_ORDER.index)
        print("%3d %-18s score %3d  %-22s %s%s" % (
            index + 1, fx["name"], board_score(fx), " ".join(fx["words"]),
            ",".join(tags), "  [breather]" if index + 1 in BREATHERS else ""))
    print("")
    print("idea schedule:")
    for number in sorted(INTRO):
        print("  board %3d: %s" % (number, INTRO[number]))
    print("boards=%d ideas=%d breathers=%d" % (len(fixtures), len(INTRO), len(BREATHER_AT)))
    print("runway estimate: %.0f minutes (%.1f hours)" % (total_minutes, total_minutes / 60))
    print("levels=%d problems=%d" % (len(fixtures), len(problems)))
    for problem in problems:
        print("PROBLEM: " + problem)
    if problems:
        return 1
    if "--write" in sys.argv:
        FACTORY.write_text(factory_source(fixtures), encoding="utf-8")
        print("wrote " + str(FACTORY))
    return 0


FRESH_NUMBERS = tuple(range(TOTAL + 1, TOTAL + 10))   # 181..189: no breathers, no intros
FRESH_DEFAULT = 20

# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Jam Jar Row", "Sunday Porch", "Tea Caddy", "Linen Basket", "Rolling Pin",
    "Apple Cellar", "Sea Glass Bay", "Puffin Watch", "Lighthouse Walk", "Sailcloth Dock",
    "Tulip Border", "Beehive Corner", "Thyme Bed", "Woodland Trail", "Frost Garden",
    "Snowy Terrace", "Thunder Ridge", "Morning Mist", "Drizzle Corner", "Signal Box",
    "Depot Cafe", "Timetable Row", "Carriage Yard", "Night Train", "Guard Room",
    "Violin Studio", "Cello Corner", "Organ Loft", "Drum Room", "Hymn Chapel",
    "Ukulele Porch", "Lyric Sheet", "Rhythm Room", "Recital Hall", "Fiddle Lane",
    "Mandolin Gate", "Metronome Row", "Croquet Lawn", "Bowls Green", "Picnic Basket",
    "Pebble Beach", "Lantern Market", "Spice Stall", "Cheese Board", "Biscuit Tin",
    "Honeycomb Hall", "Quilting Bee", "Sewing Basket", "Button Box", "Mending Room",
    "Ribbon Counter", "Hat Shop", "Stationer Row", "Ink Well", "Postcard Desk",
    "Letter Rack", "Reading Nook", "Map Drawer", "Compass Hall", "Atlas Corner",
    "Telescope Hill", "Moth Window", "Fern Court", "Orchard Path", "Quince Tree",
    "Plum Lane",
]


def shipped_fixtures() -> list:
    """The shipped boards, read from the level factory file (one JSON entry per line)."""
    fixtures = []
    for line in FACTORY.read_text(encoding="utf-8").splitlines():
        if line.startswith('{"name"'):
            fixtures.append(json.loads(line.rstrip(",")))
    if len(fixtures) != TOTAL:
        raise SystemExit("expected %d shipped boards in %s, found %d" % (TOTAL, FACTORY, len(fixtures)))
    return fixtures


def fresh_main(argv: list) -> int:
    import time

    def option(flag: str, default):
        return argv[argv.index(flag) + 1] if flag in argv else default

    seed_text = option("--fresh", None)
    if seed_text is None or not seed_text.lstrip("-").isdigit():
        print("usage: word-search-shores.py --fresh SEED [--count N] [--out PATH]")
        return 2
    seed = int(seed_text)
    count = int(option("--count", FRESH_DEFAULT))
    out_path = option("--out", None)
    if seed == SEED:
        print("seed %d is the shipped seed; pick another" % seed)
        return 2

    started = time.perf_counter()
    shipped = shipped_fixtures()
    shipped_problems = verify(shipped) + breather_problems(shipped)
    if shipped_problems:
        print("shipped boards do not verify; fix them first")
        for problem in shipped_problems:
            print("PROBLEM: " + problem)
        return 1
    shipped_keys = {canonical(fx["letters"], fx["words"]) for fx in shipped}
    shipped_sets = {frozenset(fx["words"]) for fx in shipped}
    shipped_names = {fx["name"] for fx in shipped}
    usage: dict = {}
    for fx in shipped:
        for w in fx["words"]:
            usage[w] = usage.get(w, 0) + 1
    USED_SETS.clear()
    USED_SETS.update(shipped_sets)

    rng = random.Random(seed)
    fresh: list = []
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    taken = set(shipped_names) | {title for theme in THEMES.values() for title in theme["titles"]}
    name_pool = [name for name in FRESH_NAMES if name not in taken]
    for index in range(count):
        number = FRESH_NUMBERS[index % len(FRESH_NUMBERS)]
        try:
            fx, _tags, _score = draw_board(number, rng, usage, set(IDEA_ORDER), [], None)
        except SystemExit:
            break
        if index >= len(name_pool):
            break
        fx["name"] = name_pool[index]
        taken.add(fx["name"])
        for w in fx["words"]:
            usage[w] = usage.get(w, 0) + 1
        USED_SETS.add(frozenset(fx["words"]))
        fresh.append(fx)

    made = len(fresh)
    problems = verify(shipped + fresh) if fresh else []
    duplicates = sum(1 for fx in fresh
                     if canonical(fx["letters"], fx["words"]) in shipped_keys
                     or frozenset(fx["words"]) in shipped_sets)
    verified = made if not problems and duplicates == 0 else 0
    for problem in problems:
        print("PROBLEM: " + problem)
    if out_path:
        Path(out_path).write_text(json.dumps(fresh, ensure_ascii=False, indent=1), encoding="utf-8")
        print("wrote %d boards to %s" % (made, out_path))
    seconds = time.perf_counter() - started
    print("FRESH word-search-shores seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, made, verified, duplicates, seconds))
    return 0 if made == verified == count else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    sys.exit(main())
