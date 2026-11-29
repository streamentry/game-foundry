#!/usr/bin/env python3
"""Word Ladder Lane level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the six shipped ladders verbatim and appends 54 generated ladders, then
breather_order() fixes the board order (levels 1..60). Every ladder is proven with a breadth-first search over
the shown word cards: the shortest route from start to goal must have exactly
`moves` steps and must be the only shortest route. An exhaustive count of
`moves`-step routes mirrors games/word-ladder-lane/scripts/rules.gd
count_solutions() for the same board and must also equal 1.

The word pool is hand-curated: common, everyday, inoffensive English words only.
Nothing is read from a system dictionary.

Default: print the complete games/word-ladder-lane/scripts/level_factory.gd to
stdout. --write: rewrite that factory file in place. The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/word-ladder-lane.py [--write]
"""
import json
import random
import sys
from collections import Counter
from pathlib import Path

SEED = 20261129
COUNT = 60
MAX_CARDS = 9  # progress.gd MAX_VALUE: a card number must be one digit
MIN_MOVES, MAX_MOVES = 2, 6  # rules.gd valid_level bounds
MAX_REUSE = 3  # QA L10: no word appears (as endpoint or card) on more than 3 boards
BREATHERS = (9, 18, 27, 36, 45, 54)  # QA L6: 1-based board numbers that must be breathers
FACTORY = Path(__file__).resolve().parents[2] / "games/word-ladder-lane/scripts/level_factory.gd"

# The six shipped ladders, kept verbatim as levels 1..6 (sorted card lists).
SHIPPED = [
    {"name": "From Cold to Warm", "start": "COLD", "goal": "WARM",
     "words": ["BOLD", "CARD", "COLT", "CORD", "WARD", "WARM"], "moves": 4, "reference": [4, 2, 5, 6]},
    {"name": "Head to Tail", "start": "HEAD", "goal": "TAIL",
     "words": ["HEAL", "HEAP", "TAIL", "TALL", "TEAL", "TEAR", "TELL"], "moves": 5, "reference": [1, 5, 7, 4, 3]},
    {"name": "Sand to Need", "start": "SAND", "goal": "NEED",
     "words": ["BAND", "BEND", "NEED", "SEED", "SEND"], "moves": 3, "reference": [5, 4, 3]},
    {"name": "Fire to Love", "start": "FIRE", "goal": "LOVE",
     "words": ["DIVE", "DOVE", "FINE", "FIVE", "LONE", "LOVE"], "moves": 4, "reference": [4, 1, 2, 6]},
    {"name": "Books to Polls", "start": "BOOK", "goal": "POLL",
     "words": ["COOK", "COOL", "FOOL", "LOOK", "POLL", "POOL"], "moves": 4, "reference": [1, 2, 6, 5]},
    {"name": "Game to Lane", "start": "GAME", "goal": "LANE",
     "words": ["DATE", "GATE", "GAVE", "LANE", "LATE"], "moves": 3, "reference": [2, 5, 4]},
]

# Hand-curated pool of common, everyday, inoffensive four-letter words.
POOL_TEXT = """
BACK BAKE BALL BAND BANK BARK BARN BASE BASH BATH BEAM BEAR BEAT
BEEN BELL BELT BEND BEST BIKE BILL BIND BIRD BITE BLOW BLUE BOAT BODY BOLD BOLT
BOND BONE BOOK BOOT BORE BOSS BOWL BUMP BURN BUSH BUSY CAGE CAKE CALL CALM CAME
CAMP CANE CARD CARE CART CASE CASH CAST CAVE CELL CHAT CHIP CITY CLAM CLAP CLAW
CLAY CLIP CLUB CLUE COAL COAT CODE COIN COLD COMB COME COOK COOL CORE CORN COST
CRAB CREW CROP CROW CUBE CURE CURL DAMP DARE DARK DART DASH DATE DAWN DEAL DEAR
DEBT DECK DEEP DEER DENT DESK DIAL DICE DIET DINE DIRT DISH DIVE DOCK DOLL DOME
DOOR DOSE DOVE DOWN DOZE DRAG DRAW DRIP DROP DRUM DUCK DUST DUTY EACH EARN EASE
EAST EASY EDGE EVEN EVER FACE FACT FADE FAIL FAIR FALL FAME FARM FAST FATE FEED
FEEL FEET FELL FELT FILE FILL FILM FIND FINE FIRE FIRM FISH FLAG FLAT FLOW FOAM
FOLD FOOD FOOT FORK FORM FORT FOUR FREE FROG FUEL FULL FUND FUSE GAIN GAME GATE
GAVE GEAR GIFT GIRL GLAD GLOW GLUE GOAL GOAT GOLD GOLF GOOD GRAB GRIN GRIP GROW
HAIL HAIR HALF HALL HAND HANG HARD HARM HAVE HAWK HEAD HEAL HEAP HEAR HEAT HEEL
HELD HELP HERB HERD HERE HERO HIDE HIGH HIKE HILL HINT HIRE HOLD HOLE HOME HOOD
HOOK HOPE HORN HOSE HOUR HUGE HUNG HUNT HURT INCH ITEM JOIN JOKE JUMP KEEN KEEP
KEPT KICK KIND KING KITE KNEE KNEW KNOT KNOW LACE LACK LAKE LAMB LAMP LAND LANE
LAST LATE LAWN LAZY LEAD LEAF LEAN LEAP LEFT LEND LENS LESS LIFE LIFT LIKE LIME
LINE LINK LION LIST LIVE LOAD LOAF LOAN LOCK LONG LOOK LOOP LORD LOSE LOSS LOST
LOUD LOVE LUCK MAIL MAIN MAKE MALE MALL MANY MARK MASK MASS MATE MATH MAZE MEAL
MEAN MEAT MEET MELT MENU MESS MILD MILE MILK MILL MIND MINE MINT MISS MIST MOLD
MOLE MOOD MOON MORE MOST MOTH MOVE MUCH MUST NAIL NAME NEAR NEAT NEED NEST NEWS
NEXT NICE NINE NOSE NOTE OPEN OVEN OVER PACE PACK PAGE PAID PAIL PAIN PAIR PALM
PARK PART PASS PAST PATH PEAK PEAR PEEL PICK PIER PILE PINE PINK PIPE PLAN PLAY
PLOT PLUG PLUM POEM POLE POLL POND POOL POOR PORT POST POUR PRAY PULL PUMP PUSH
QUIT RACE RAFT RAGE RAIL RAIN RANK RARE RATE READ REAL REAR REST RICE RICH RIDE
RING RIPE RISE RISK ROAD ROAR ROBE ROCK ROLE ROLL ROOF ROOM ROOT ROPE ROSE RULE
RUNG RUSH RUST SAFE SAGE SAIL SALE SALT SAME SAND SEAL SEAM SEAT SEED SEEK SEEN
SELF SELL SEND SHED SHIP SHOE SHOP SHOW SHUT SICK SIDE SIGN SILK SINK SIZE SKIN
SKIP SLAB SLIM SLIP SLOW SNAP SNOW SOAP SOCK SOFT SOIL SOLD SOLE SONG SOON SORE
SORT SOUL SOUP SOUR SPIN SPOT STAR STAY STEM STEP STIR STOP SUIT SURE TAIL TAKE
TALE TALK TALL TAME TANK TAPE TASK TEAM TEAR TEEN TELL TENT TERM TEST TEXT THIN
TIDE TIDY TILE TIME TINY TIRE TOAD TOLD TOLL TOOL TORN TOSS TOUR TOWN TRAM TRAP
TRAY TREE TRIM TRIP TRUE TUBE TUNE TURN TWIN TYPE UGLY UNIT VAST VEIN VEST VIEW
VINE VOTE WADE WAGE WAIT WAKE WALK WALL WANT WARD WARM WARN WASH WAVE WEAK WEAR
WEED WEEK WELL WEST WIDE WILD WILL WIND WINE WING WIRE WISE WISH WOLF WOOD WOOL
WORD WORE WORK WORM WRAP YARD YARN YEAR ZONE
"""
POOL = sorted(set(POOL_TEXT.split()))


def one_letter(a: str, b: str) -> bool:
    return len(a) == 4 and len(b) == 4 and sum(x != y for x, y in zip(a, b)) == 1


def shortest_route(start: str, goal: str, cards: list):
    """Layered BFS over start plus the shown cards. Returns (distance, number of shortest routes)."""
    nodes = set(cards) | {start}
    dist = {start: 0}
    ways = {start: 1}
    layer = [start]
    depth = 0
    while layer and goal not in dist:
        depth += 1
        found = {}
        for u in layer:
            for v in nodes:
                if v not in dist and one_letter(u, v):
                    found[v] = found.get(v, 0) + ways[u]
        for v, w in found.items():
            dist[v] = depth
            ways[v] = w
        layer = list(found)
    return dist.get(goal), ways.get(goal, 0)


def count_routes(start: str, goal: str, cards: list, length: int, limit: int = 2) -> int:
    """Mirror of rules.gd count_solutions: simple routes of exactly `length` steps ending at goal."""
    total = 0

    def walk(current: str, used: set, depth: int) -> None:
        nonlocal total
        if total >= limit:
            return
        if depth == length:
            if current == goal:
                total += 1
            return
        for v in cards:
            if v not in used and one_letter(current, v):
                walk(v, used | {v}, depth + 1)

    walk(start, {start}, 0)
    return total


def check_level(level: dict) -> None:
    """Raise AssertionError unless the level satisfies rules.gd and has one shortest ladder."""
    start, goal, words, moves = level["start"], level["goal"], level["words"], level["moves"]
    assert MIN_MOVES <= moves <= MAX_MOVES, level["name"]
    assert len(words) <= MAX_CARDS and len(words) >= moves, level["name"]
    assert len(set(words)) == len(words), level["name"]
    assert all(len(w) == 4 and w == w.upper() and w.isalpha() for w in words + [start, goal]), level["name"]
    assert start not in words and goal in words, level["name"]
    distance, ways = shortest_route(start, goal, words)
    assert distance == moves, f"{level['name']}: shortest is {distance}, budget {moves}"
    assert ways == 1, f"{level['name']}: {ways} shortest ladders"
    assert count_routes(start, goal, words, moves, 2) == 1, level["name"]
    route = [words[i - 1] for i in level["reference"]]
    assert len(route) == moves and route[-1] == goal, level["name"]
    previous = start
    for word in route:
        assert one_letter(previous, word), level["name"]
        previous = word


def generate() -> list:
    rng = random.Random(SEED)
    neighbours = {w: [v for v in POOL if one_letter(w, v)] for w in POOL}
    used_pairs = {(s["start"], s["goal"]) for s in SHIPPED}
    used_names = {s["name"] for s in SHIPPED}
    used_sets = {tuple(sorted(s["words"])) for s in SHIPPED}
    uses = {}
    for s in SHIPPED:
        for w in set(s["words"]) | {s["start"], s["goal"]}:
            uses[w] = uses.get(w, 0) + 1
    generated = []
    new_count = COUNT - len(SHIPPED)
    for k in range(new_count):
        frac = k / (new_count - 1)
        moves = 3 if k < 10 else 4 if k < 26 else 5 if k < 42 else 6
        target = min(MAX_CARDS, round(5 + 4 * frac))
        level = None
        for _ in range(400000):
            path = [rng.choice(POOL)]
            while len(path) <= moves:
                options = [v for v in neighbours[path[-1]] if v not in path]
                if not options:
                    break
                path.append(rng.choice(options))
            if len(path) != moves + 1:
                continue
            start, goal = path[0], path[-1]
            if (start, goal) in used_pairs or f"{start.title()} to {goal.title()}" in used_names:
                continue
            cards = set(path[1:])
            near = sorted({v for p in path for v in neighbours[p]} - set(path))
            while len(cards) < target:
                pick = rng.choice(near) if near and rng.random() < 0.6 else rng.choice(POOL)
                if pick != start:
                    cards.add(pick)
            words = sorted(cards)
            if tuple(words) in used_sets:
                continue
            if any(uses.get(w, 0) >= MAX_REUSE for w in set(words) | {start, goal}):
                continue
            candidate = {
                "name": f"{start.title()} to {goal.title()}",
                "start": start,
                "goal": goal,
                "words": words,
                "moves": moves,
                "reference": [words.index(w) + 1 for w in path[1:]],
            }
            try:
                check_level(candidate)
            except AssertionError:
                continue
            level = candidate
            break
        if level is None:
            raise SystemExit(f"could not build generated level {SHIPPED.__len__() + k + 1}")
        used_pairs.add((level["start"], level["goal"]))
        used_names.add(level["name"])
        used_sets.add(tuple(level["words"]))
        for w in set(level["words"]) | {level["start"], level["goal"]}:
            uses[w] = uses.get(w, 0) + 1
        generated.append(level)
    return generated


def score(level: dict) -> int:
    """Board difficulty: 10 per step in the budget, plus shown cards, plus dead-end cards.

    A dead-end card is a shown card that is not on the shortest route. The route is the
    reference ladder, which check_level() proves is the only shortest one.
    """
    route = {level["words"][i - 1] for i in level["reference"]}
    dead = sum(1 for w in level["words"] if w not in route)
    return level["moves"] * 10 + len(level["words"]) + dead


def _breather_ok(seq: list, b: int) -> bool:
    """Index b is a breather: below the mean of the 4 scores before it and below the next."""
    if b < 4 or b + 1 >= len(seq):
        return False
    return 4 * seq[b] < sum(seq[b - 4:b]) and seq[b] < seq[b + 1]


def _orderings(values: list):
    """Every distinct ordering of a sorted list of scores, in lexicographic order."""
    counts = Counter(values)
    keys = sorted(counts)

    def walk(prefix: list):
        if len(prefix) == len(values):
            yield tuple(prefix)
            return
        for key in keys:
            if counts[key]:
                counts[key] -= 1
                prefix.append(key)
                yield from walk(prefix)
                prefix.pop()
                counts[key] += 1

    yield from walk([])


def breather_order(levels: list) -> list:
    """Pure, fixed board order. Move-count bands ascend (3, 4, 5, 6 moves). Inside a band,
    the score sequence with the fewest drops between neighbours is chosen among those that
    keep board 1 the easiest (first band only) and make each BREATHERS board a breather.
    Boards with the same score keep name order. Same input gives the same output."""
    ordered = []
    for moves in sorted({level["moves"] for level in levels}):
        band = sorted((lv for lv in levels if lv["moves"] == moves),
                      key=lambda lv: (score(lv), lv["name"]))
        start, n = len(ordered), len(band)
        local = [p - 1 - start for p in BREATHERS if 0 <= p - 1 - start < n]
        values = [score(lv) for lv in band]
        best = None
        for seq in _orderings(values):
            if start == 0 and seq[0] != values[0]:
                continue
            if not all(_breather_ok(list(seq), b) for b in local):
                continue
            drops = sum(1 for a, c in zip(seq, seq[1:]) if c < a)
            if best is None or (drops, seq) < best:
                best = (drops, seq)
        assert best is not None, f"no breather order for the {moves}-move band"
        pools = {}
        for lv in band:  # already in name order within each score
            pools.setdefault(score(lv), []).append(lv)
        ordered.extend(pools[value].pop(0) for value in best[1])
    assert sorted(lv["name"] for lv in ordered) == sorted(lv["name"] for lv in levels)
    scored = [score(lv) for lv in ordered]
    assert scored[0] == min(scored), "board 1 must be the easiest board"
    for p in BREATHERS:
        assert _breather_ok(scored, p - 1), f"board {p} is not a breather"
    return ordered


def factory_text(levels: list) -> str:
    rows = ",\n".join(json.dumps(level, separators=(",", ":")) for level in levels)
    return (
        "extends RefCounted\n"
        "## Original curated four-letter one-step word ladders with a single\n"
        "## shortest sequence among the explicitly available word cards.\n"
        "## Generated by tools/levelgen/word-ladder-lane.py; the order is breather_order().\n"
        f"const COUNT:int={len(levels)}\n"
        "const FIXTURES:Array=[\n"
        f"{rows}\n"
        "]\n"
        "static func make(index:int)->Dictionary:\n"
        "    var item:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]\n"
        "    return {\"name\":item[\"name\"],\"size\":item[\"moves\"],\"start\":item[\"start\"],\n"
        "        \"goal\":item[\"goal\"],\"words\":item[\"words\"].duplicate(),\"moves\":item[\"moves\"]}\n"
        "static func reference_solution(index:int)->Array:\n"
        "    return FIXTURES[clampi(index,0,COUNT-1)][\"reference\"].duplicate()\n"
    )


def main() -> None:
    assert all(len(w) == 4 and w.isalpha() and w == w.upper() for w in POOL)
    levels = breather_order(SHIPPED + generate())
    assert len(levels) == COUNT
    names = [level["name"] for level in levels]
    assert len(set(names)) == COUNT, "names must be unique"
    signatures = {(level["start"], level["goal"], tuple(level["words"])) for level in levels}
    assert len(signatures) == COUNT, "levels must be distinct"
    for level in levels:
        check_level(level)
    reuse = {}
    for level in levels:
        for w in set(level["words"]) | {level["start"], level["goal"]}:
            reuse[w] = reuse.get(w, 0) + 1
    over = {w: n for w, n in reuse.items() if n > MAX_REUSE}
    assert not over, f"words on more than {MAX_REUSE} boards: {over}"
    text = factory_text(levels)
    summary = [f"levels={COUNT} pool={len(POOL)} words"]
    for number, level in enumerate(levels, start=1):
        summary.append(f"{number:2d} {level['name']:<18} moves={level['moves']} cards={len(level['words'])} score={score(level)}")
    print("\n".join(summary), file=sys.stderr)
    if "--write" in sys.argv:
        FACTORY.write_text(text, encoding="utf-8")
        print(f"wrote {FACTORY}", file=sys.stderr)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
