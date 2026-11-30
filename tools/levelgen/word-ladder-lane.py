#!/usr/bin/env python3
"""Word Ladder Lane level generator and verifier (Python 3 stdlib only, fixed seed).

Builds COUNT boards in a fixed order. Every board is a one-letter-step ladder: the
shortest route from START to GOAL has exactly `moves` steps and is the only shortest
route, and an exhaustive count of `moves`-step routes mirrors games/word-ladder-lane/
scripts/rules.gd count_solutions() and must equal 1.

Ideas: SCHEDULE lists each idea with the board that introduces it. ideas_of() computes
a board's idea tags from its data; games/word-ladder-lane/scripts/level_plan.gd mirrors
it. main() asserts that board k introduces exactly the scheduled idea, that no idea is
missing, and that the breather rule holds.

The word pool is hand-curated: common, everyday, inoffensive English words only.
Nothing is read from a system dictionary.

Default: print the complete games/word-ladder-lane/scripts/level_factory.gd to stdout.
--write: rewrite that factory file in place. The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/word-ladder-lane.py [--write]
         python3 tools/levelgen/word-ladder-lane.py --fresh SEED [--count N] [--out PATH]
"""
import json
import random
import sys
import time
from pathlib import Path

SEED = 20261129
COUNT = 200
MAX_CARDS = 9  # progress.gd MAX_VALUE: a card number must be one digit
MIN_MOVES, MAX_MOVES = 2, 6  # rules.gd valid_level bounds
MAX_REUSE = 3  # QA L10: no word appears (as endpoint or card) on more than 3 boards
GAP = 12  # G6: a new idea at least every 12 boards, the last one at or after COUNT - GAP
ATTEMPTS = 400000
VOWELS = "AEIOU"
FACTORY = Path(__file__).resolve().parents[2] / "games/word-ladder-lane/scripts/level_factory.gd"

# Ideas in the order they first appear: (board number, tag). Board 1 has no idea.
# Move and card ideas are cumulative: a 5-move board also carries m4, a 7-card board c6.
SCHEDULE = [
    (2, "dbl"), (8, "trap"), (20, "m4"), (32, "last"), (44, "c6"), (56, "vv"), (68, "m5"),
    (80, "vc"), (92, "cv"), (104, "decoy"), (116, "c7"), (128, "m6"), (140, "goal_trap"),
    (152, "c8"), (164, "goal_trap2"), (176, "trap2"), (188, "c9"),
]
IDEA_NAMES = {
    "trap": "a wrong first card: a shown card one letter from START",
    "trap2": "two wrong first cards",
    "goal_trap": "a wrong last card: a shown card one letter from GOAL",
    "goal_trap2": "two wrong last cards",
    "decoy": "a shown card one letter from a middle rung, off the route",
    "m4": "4-move ladders",
    "m5": "5-move ladders",
    "m6": "6-move ladders",
    "c6": "6 shown cards",
    "c7": "7 shown cards",
    "c8": "8 shown cards",
    "c9": "9 shown cards",
    "last": "a ladder step changes the last letter",
    "vv": "a ladder step changes a vowel to a vowel",
    "vc": "a ladder step changes a vowel to a consonant",
    "cv": "a ladder step changes a consonant to a vowel",
    "dbl": "a ladder card has two matching letters, such as the two Ls in a word",
}
PATH_TAGS = {"last", "vv", "vc", "cv", "dbl"}
STRUCTURAL = {"trap", "trap2", "goal_trap", "goal_trap2", "decoy"} | PATH_TAGS

# Hand-curated pool of common, everyday, inoffensive four-letter words (first batch).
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

# Second batch: more common, everyday, inoffensive four-letter words (curated by hand).
POOL_EXTRA_TEXT = """
ABLE ACHE ACID ACRE ACTS ADDS AGED AIDS AILS AIMS AIRY AJAR ALLY ALMS ALOE ALSO ALTO AMEN AMID ANTS APEX ARCH AREA ARIA ARMS ARMY ARTS ASKS AUNT AURA AUTO AVID AWAY AXES AXIS AXLE
BABY BAGS BAIT BALM BARE BARS BAYS BEAK BEAD BEAN BEEF BENT BETA BIAS BILE BITS BLAB BLED BLEW BLIP BLOB BLOC BLOG BLOT BLUR BOAR BOIL BOOM BORN BOWS BOYS BRAG BRAN BRAT BREW BRIM BROW BUCK BUDS BUGS BULB BULK BULL BUNK BURP BUYS BYTE
CAFE CALF CAPE CAPS CARS CASK CATS CHAR CHEF CHIN CHOP CHUM CITE CLAD CLAN CLOG CLOT CODA COLA COMA CONE COPY COZY CRAG CRIB CUBS CUFF CULT CUPS CURB CUTE CUTS CYAN
DADS DAIS DAME DEAF DEED DEFY DELL DEMO DENS DIME DIMS DINO DISC DIVA DOCS DODO DOES DOGS DOLE DOTS DOUR DRAB DREW DUAL DUCT DUEL DUET DUKE DULL DUMP DUNE DUOS DUSK DYES
EARL EARS EBBS ECHO EDIT ELKS ELMS EMIT ENDS ENVY EPIC ERAS EXAM EXIT EYES
FADS FAKE FANG FARE FAWN FEAR FEAT FERN FEUD FIGS FINS FIST FIZZ FLAK FLAP FLEA FLED FLEW FLEX FLIP FLOP FOAL FOGS FOIL FOLK FOND FONT FOOL FOUL FRAY FRET FUME FUNK FURY FUZZ
GAIT GALA GALE GANG GASP GAZE GELS GEMS GERM GILD GILL GIST GIVE GLEE GLIB GLOB GLUM GNAW GODS GOES GONE GONG GORE GOWN GRAY GREW GRID GRIM GRIT GRUB GULF GULP GUST GUTS
HALT HARE HARP HASH HATS HAUL HAZE HEFT HEMP HENS HERS HILT HIND HIPS HOGS HOLY HOPS HOST HOWL HUFF HULK HULL HUMS HUNK HUTS HYMN
ICED ICON IDEA IDLE IDOL INTO IRIS IRON ISLE ITCH
JADE JAMS JARS JAWS JAZZ JEST JETS JOBS JOGS JOLT JUDO JUGS JUNK JURY JUST
KALE KELP KEYS KIDS KILN KILT KNOB
LAID LAIR LAPS LARD LARK LASH LASS LAVA LAWS LAYS LEAK LEEK LEGS LENT LEVY LIDS LIEU LIMP LINT LIPS LISP LOBE LOFT LOGO LOOM LOON LOOT LORE LOTS LUMP LUNG LURE LURK LUSH LUTE LYRE
MAPS MARE MARS MASH MAST MATS MEEK MELD MEMO MEND MERE MESH MICE MIME MINK MIRE MOAN MOAT MOCK MODE MOOD MOPS MORN MOSS MULE MUSE MUTE MYTH
NAPE NAPS NAVY NECK NEON NERD NEWT NICK NIPS NOOK NOON NORM NOUN NUDE NUMB NUTS
OAFS OAKS OARS OATH OATS OBEY OBOE ODDS OGRE OILS OILY OKAY ONCE ONES ONLY ONTO OOZE OPAL OPTS ORAL ORBS ORES OURS OUST OVAL OWED OWLS OWNS OXEN
PACT PADS PALE PANS PANT PARS PATS PAVE PAWN PAWS PEAS PECK PEEP PERK PEST PETS PICS PIES PIGS PILL PINS PINT PITS PLEA PLOD PLOW PLUS POKE POLO POMP PONY POSH POTS POUT PRAM PREY PROD PROM PROS PUBS PUNS PUNT PUPS PURE PURR
QUAD QUAY QUIZ
RACK RAGS RAID RAKE RAMP RANG RASH RATS RAYS REAP REDO REED REIN REND RENT RIBS RIFT RIGS RIND RIOT RIPS ROAM ROBS RODE ROOK ROSY ROTS ROUT ROWS RUBS RUDE RUED RUGS RUIN RUNE RUNS RUNT RUSE RUTS
SACK SAGA SAGS SAID SAKE SANG SANK SASH SATE SAVE SAWS SCAB SCAM SCAN SCAR SEAS SECT SEEP SEWN SHAM SHOD SHOT SIFT SIGH SILO SING SIPS SIRE SITE SKIT SLAP SLAT SLED SLEW SLID SLOT SLUG SLUR SMOG SNAG SNIP SNUB SOAK SOAR SOBS SODA SOFA SOLO SOOT SOWN SPAM SPAN SPAR SPAT SPEW SPIT SPUD SPUN STAB STAG STEW STUB STUD STUN SUDS SUMO SUNG SUNK SURF SWAB SWAP SWAY SWIM
TABS TACK TACO TAGS TANG TAPS TARP TARS TEAS TECH TEMP TEND TENS TERN THAN THAT THEN THEY THUD TICK TIED TIER TIES TILT TIPS TOGA TOMB TONE TOPS TORE TOTE TRIO TROD TROT TUBA TUCK TUFT TUNA TUSK TWIG
UNDO UPON URGE USED
VAIN VALE VANS VARY VASE VEAL VEER VEIL VENT VERB VETO VICE VILE VISA VOID VOLT VOWS
WAGS WAIL WAND WANE WARP WARS WARY WAXY WEAN WEBS WEEP WEIR WELD WELT WHAT WHEN WHIM WHIP WHOM WICK WIFE WILT WINS WINK WIPE WIRY WITH WOKE WOMB WOOS WORN WOVE WREN WRIT
YAKS YAMS YANK YAWN YEAH YELL YELP YOGA YOKE YOLK YORE YOUR YUCK
ZANY ZEAL ZERO ZEST ZINC ZOOM ZIPS
"""
# Words removed for a calm adult audience (unpleasant or slangy). Also in the test blocklist.
EXCLUDED = {"GORE", "BILE", "VILE", "BURP", "BRAT", "OAFS", "NERD", "SPAM", "YEAH", "SCAB", "BLAB"}
POOL = sorted((set(POOL_TEXT.split()) | set(POOL_EXTRA_TEXT.split())) - EXCLUDED)


def moves_of(k: int) -> int:
    """Move budget of 1-based board k. Changes happen only at breather-safe boards."""
    return 3 if k < 20 else 4 if k < 68 else 5 if k < 128 else 6


def is_breather(k: int) -> bool:
    return k % 9 == 0 and k < COUNT


def cards_of(k: int) -> int:
    """Shown card count of board k. Breathers show one card fewer, when that still covers the moves."""
    top = 5 if k < 44 else 6 if k < 116 else 7 if k < 152 else 8 if k < 188 else 9
    if is_breather(k) and top - 1 >= moves_of(k):
        return top - 1
    return top


def one_letter(a: str, b: str) -> bool:
    return len(a) == 4 and len(b) == 4 and sum(x != y for x, y in zip(a, b)) == 1


def has_double(word: str) -> bool:
    return any(word[i] == word[j] for i in range(4) for j in range(i + 1, 4))


def step_tags(ladder: list) -> set:
    """Path-level ideas: a step that changes the last letter, vowel/consonant changes, and a ladder
    card with two matching letters. Steps that change the first, second or third letter
    (consonant to consonant) are the core."""
    out = set()
    for card in ladder[1:]:
        if has_double(card):
            out.add("dbl")
    for a, b in zip(ladder, ladder[1:]):
        i = next(j for j in range(4) if a[j] != b[j])
        if i == 3:
            out.add("last")
        old, new = a[i], b[i]
        if old in VOWELS and new in VOWELS:
            out.add("vv")
        elif old in VOWELS:
            out.add("vc")
        elif new in VOWELS:
            out.add("cv")
    return out


def ideas_of(level: dict) -> set:
    """Idea tags of a board, computed from its data (mirrored by scripts/level_plan.gd)."""
    words, start, goal = level["words"], level["start"], level["goal"]
    route = [words[i - 1] for i in level["reference"]]
    tags = step_tags([start] + route)
    moves, n = level["moves"], len(words)
    if moves >= 4:
        tags.add("m4")
    if moves >= 5:
        tags.add("m5")
    if moves >= 6:
        tags.add("m6")
    for k in (6, 7, 8, 9):
        if n >= k:
            tags.add(f"c{k}")
    on_route = set(route)
    extra = [w for w in words if w not in on_route]
    traps = sum(1 for w in extra if one_letter(start, w))
    if traps >= 1:
        tags.add("trap")
    if traps >= 2:
        tags.add("trap2")
    goal_traps = sum(1 for w in extra if one_letter(goal, w))
    if goal_traps >= 1:
        tags.add("goal_trap")
    if goal_traps >= 2:
        tags.add("goal_trap2")
    mids = route[:-1]
    if any(one_letter(r, w) for w in extra for r in mids):
        tags.add("decoy")
    return tags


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


def build_board(k: int, rng: random.Random, neighbours: dict, uses: dict,
                pairs: set, sets: set, names: set) -> dict:
    """Random search for board k that meets the move and card counts and the idea schedule."""
    m, n = moves_of(k), cards_of(k)
    allowed = {tag for b, tag in SCHEDULE if b <= k}
    # Structural ideas introduced on this board, or on one of the two boards before it (used again
    # on the next boards). Move and card ideas follow from moves_of() and cards_of().
    required = {tag for b, tag in SCHEDULE if k - 2 <= b <= k and tag in STRUCTURAL}

    def free(w: str) -> bool:
        return uses.get(w, 0) < MAX_REUSE

    for _ in range(ATTEMPTS):
        start = rng.choice(POOL)
        if not free(start):
            continue
        path = [start]
        while len(path) <= m:
            # Induced path: a new rung may touch only the rung before it, so the route is not shortcut.
            opts = [v for v in neighbours[path[-1]]
                    if v not in path and free(v) and not any(one_letter(v, p) for p in path[:-1])]
            if not opts:
                break
            path.append(rng.choice(opts))
        if len(path) != m + 1:
            continue
        goal = path[-1]
        tags = step_tags(path)
        if not tags <= allowed or not (required & PATH_TAGS) <= tags:
            continue
        route = path[1:]
        used = set(path)
        cards = list(route)

        def pick_neighbour(word: str):
            options = [v for v in neighbours[word] if v not in used and v not in cards and free(v)]
            return rng.choice(options) if options else None

        ok = True
        need_traps = 2 if "trap2" in required else 1 if "trap" in required else 0
        need_goal_traps = 2 if "goal_trap2" in required else 1 if "goal_trap" in required else 0
        for _ in range(need_traps):
            w = pick_neighbour(start)
            if w is None:
                ok = False
                break
            cards.append(w)
        for _ in range(need_goal_traps if ok else 0):
            w = pick_neighbour(goal)
            if w is None:
                ok = False
                break
            cards.append(w)
        if ok and "decoy" in required:
            w = pick_neighbour(rng.choice(route[:-1]))
            if w is None:
                ok = False
            else:
                cards.append(w)
        if not ok or len(cards) > n:
            continue
        # Filler cards must not bring in an idea this board does not allow yet.
        barred = set()
        if "trap" not in allowed:
            barred |= set(neighbours[start])
        if "goal_trap" not in allowed:
            barred |= set(neighbours[goal])
        if "decoy" not in allowed:
            for r in route[:-1]:
                barred |= set(neighbours[r])
        while len(cards) < n:
            w = rng.choice(POOL)
            if w in used or w in cards or w in barred or not free(w):
                continue
            cards.append(w)
        words = sorted(cards)
        ends = sorted([start, goal])
        pair = f"{ends[0]}/{ends[1]}"
        set_key = ",".join(words)
        name = f"{start.title()} to {goal.title()}"
        if pair in pairs or set_key in sets or name in names:
            continue
        candidate = {
            "name": name,
            "start": start,
            "goal": goal,
            "words": words,
            "moves": m,
            "reference": [words.index(w) + 1 for w in route],
        }
        got = ideas_of(candidate)
        if not got <= allowed or not required <= got:
            continue
        try:
            check_level(candidate)
        except AssertionError:
            continue
        return candidate
    raise SystemExit(f"could not build board {k}")


def generate() -> list:
    rng = random.Random(SEED)
    neighbours = {w: [v for v in POOL if one_letter(w, v)] for w in POOL}
    uses: dict = {}
    pairs: set = set()
    sets: set = set()
    names: set = set()
    boards = []
    for k in range(1, COUNT + 1):
        level = build_board(k, rng, neighbours, uses, pairs, sets, names)
        ends = sorted([level["start"], level["goal"]])
        pairs.add(f"{ends[0]}/{ends[1]}")
        sets.add(",".join(level["words"]))
        names.add(level["name"])
        for w in set(level["words"]) | {level["start"], level["goal"]}:
            uses[w] = uses.get(w, 0) + 1
        boards.append(level)
    return boards


def score(level: dict) -> int:
    """Board difficulty: 10 per step in the budget, plus shown cards, plus dead-end cards.

    A dead-end card is a shown card that is not on the shortest route. Every route card is
    on the route, so dead-end cards = shown cards - moves and the score is 9 * moves + 2 * cards.
    """
    route = {level["words"][i - 1] for i in level["reference"]}
    dead = sum(1 for w in level["words"] if w not in route)
    return level["moves"] * 10 + len(level["words"]) + dead


def breather_ok(seq: list, b: int) -> bool:
    """Index b is a breather: same move count as the 4 boards before it, score below their
    mean and below the board after it."""
    if b < 4 or b + 1 >= len(seq):
        return False
    return 4 * seq[b] < sum(seq[b - 4:b]) and seq[b] < seq[b + 1]


def factory_text(levels: list) -> str:
    rows = ",\n".join(json.dumps(level, separators=(",", ":")) for level in levels)
    return (
        "extends RefCounted\n"
        "## Original curated four-letter one-step word ladders with a single\n"
        "## shortest sequence among the explicitly available word cards.\n"
        "## Generated by tools/levelgen/word-ladder-lane.py (the order is its SCHEDULE).\n"
        f"const COUNT:int={len(levels)}\n"
        "const FIXTURES:Array=[\n"
        f"{rows}\n"
        "]\n"
        "static func make(index:int)->Dictionary:\n"
        "    var item:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]\n"
        "    return {\"name\":item[\"name\"],\"size\":item[\"moves\"],\"start\":item[\"start\"],\n"
        "        \"goal\":item[\"goal\"],\"words\":item[\"words\"].duplicate(),\"moves\":item[\"moves\"],\n"
        "        \"reference\":item[\"reference\"].duplicate()}\n"
        "static func reference_solution(index:int)->Array:\n"
        "    return FIXTURES[clampi(index,0,COUNT-1)][\"reference\"].duplicate()\n"
    )


def verify(levels: list) -> list:
    """Every check the game's tests also make, plus the idea schedule and breather rule."""
    assert len(levels) == COUNT, len(levels)
    assert all(len(w) == 4 and w.isalpha() and w == w.upper() for w in POOL)
    assert len({level["name"] for level in levels}) == COUNT, "names must be unique"
    signatures = {(level["start"], level["goal"], tuple(level["words"])) for level in levels}
    assert len(signatures) == COUNT, "levels must be distinct"
    pairs = set()
    for level in levels:
        ends = tuple(sorted([level["start"], level["goal"]]))
        assert ends not in pairs, f"{level['name']} repeats a start/goal pair"
        pairs.add(ends)
        check_level(level)
    reuse: dict = {}
    for level in levels:
        for w in set(level["words"]) | {level["start"], level["goal"]}:
            reuse[w] = reuse.get(w, 0) + 1
    over = {w: n for w, n in reuse.items() if n > MAX_REUSE}
    assert not over, f"words on more than {MAX_REUSE} boards: {over}"

    seen: set = set()
    introduced = []
    for number, level in enumerate(levels, start=1):
        tags = ideas_of(level)
        new = tags - seen
        expected = {tag for b, tag in SCHEDULE if b == number}
        assert new == expected, f"board {number}: new ideas {sorted(new)}, scheduled {sorted(expected)}"
        assert tags <= set(IDEA_NAMES), f"board {number} has an unnamed idea"
        if new:
            introduced.append(number)
        seen |= tags
        assert moves_of(number) == level["moves"] and cards_of(number) == len(level["words"]), \
            f"board {number}: move or card count differs from the schedule"
    assert len(introduced) == len(SCHEDULE)
    gaps = [b - a for a, b in zip([1] + introduced, introduced)]
    assert max(gaps) <= GAP, f"idea gap {max(gaps)} exceeds {GAP}"
    assert introduced[-1] >= COUNT - GAP, f"last idea at {introduced[-1]}, needs >= {COUNT - GAP}"
    counts = [len(ideas_of(level)) for level in levels]
    assert counts[0] == min(counts), "board 1 must have the fewest ideas"

    scored = [score(level) for level in levels]
    for b in range(COUNT):
        if is_breather(b + 1):
            assert breather_ok(scored, b), f"board {b + 1} is not a breather"
    return introduced


def main() -> None:
    levels = generate()
    introduced = verify(levels)
    text = factory_text(levels)
    summary = [f"levels={COUNT} pool={len(POOL)} words, idea boards={introduced}"]
    breathers = [k for k in range(1, COUNT + 1) if is_breather(k)]
    summary.append(f"breathers={breathers}")
    summary.append(f"runway at 2.5 min per board = {COUNT * 2.5:.0f} min")
    for number, level in enumerate(levels, start=1):
        if number in {1, 2, 3, 9, 20, 56, 68, 116, 128, 188} or is_breather(number):
            summary.append(f"{number:3d} {level['name']:<18} moves={level['moves']} cards={len(level['words'])} "
                           f"score={score(level)} ideas={sorted(ideas_of(level))}")
    print("\n".join(summary), file=sys.stderr)
    if "--write" in sys.argv:
        FACTORY.write_text(text, encoding="utf-8")
        print(f"wrote {FACTORY}", file=sys.stderr)
    else:
        sys.stdout.write(text)


def fresh_main(argv: list) -> int:
    """--fresh SEED [--count N] [--out PATH]: new ladders from the same pool and builder.

    Each new board uses build_board() with a random board number k (move and card counts
    follow k), the same check_level() rules, and the reuse cap MAX_REUSE counted over the
    shipped boards plus the fresh ones. Shipped start/goal pairs, card sets and names are
    never repeated. Writes nothing under games/; --out writes JSON only to the path given.
    No new words are written: the pool is the shipped POOL.
    """
    seed = int(argv[argv.index("--fresh") + 1])
    count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 20
    out_path = argv[argv.index("--out") + 1] if "--out" in argv else None
    start = time.time()
    shipped = generate()
    neighbours = {w: [v for v in POOL if one_letter(w, v)] for w in POOL}
    uses: dict = {}
    pairs: set = set()
    sets: set = set()
    names: set = set()
    for level in shipped:
        ends = sorted([level["start"], level["goal"]])
        pairs.add(f"{ends[0]}/{ends[1]}")
        sets.add(",".join(level["words"]))
        names.add(level["name"])
        for w in set(level["words"]) | {level["start"], level["goal"]}:
            uses[w] = uses.get(w, 0) + 1
    shipped_keys = {(l["start"], l["goal"], tuple(l["words"])) for l in shipped}
    rng = random.Random(seed)
    made: list = []
    attempts = 0
    while len(made) < count and attempts < count * 4:
        attempts += 1
        k = rng.randint(1, COUNT)
        try:
            level = build_board(k, rng, neighbours, uses, pairs, sets, names)
        except SystemExit:
            continue
        ends = sorted([level["start"], level["goal"]])
        pairs.add(f"{ends[0]}/{ends[1]}")
        sets.add(",".join(level["words"]))
        names.add(level["name"])
        for w in set(level["words"]) | {level["start"], level["goal"]}:
            uses[w] = uses.get(w, 0) + 1
        made.append(level)
    verified = 0
    for level in made:
        try:
            check_level(level)
            verified += 1
        except AssertionError:
            pass
    over = {w: n for w, n in uses.items() if n > MAX_REUSE}
    shipped_duplicates = sum(1 for l in made if (l["start"], l["goal"], tuple(l["words"])) in shipped_keys)
    if out_path:
        with open(out_path, "w", encoding="utf-8") as handle:
            json.dump({"seed": seed, "boards": made}, handle, indent=1)
    print("reuse cap over shipped plus fresh: %s" % ("ok" if not over else "over %s" % sorted(over)),
          file=sys.stderr)
    print("FRESH word-ladder-lane seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%d" % (
        seed, len(made), verified, shipped_duplicates, round(time.time() - start)))
    ok = len(made) == count and verified == count and shipped_duplicates == 0 and not over
    return 0 if ok else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        raise SystemExit(fresh_main(sys.argv))
    main()
