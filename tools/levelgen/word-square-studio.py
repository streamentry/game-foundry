#!/usr/bin/env python3
"""Word Square Studio level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the six shipped 3x3 squares verbatim as levels 1..6 and appends 54 generated
levels (7..60) with this challenge curve:

    levels  7-11   3x3, 3 cards
    levels 12-20   3x3, 4 cards (one decoy card that is never needed)
    levels 21-30   4x4, 4 cards
    levels 31-45   4x4, 5 cards (one decoy)
    levels 46-60   4x4, 6 cards (two decoys)

A level is solved when its rows (chosen from the cards, each card at most once)
read as a symmetric word square: row n equals column n. This is the rule in
games/word-square-studio/scripts/rules.gd complete().

Uniqueness: every level is proven by exhaustive search over all ordered choices of
`size` distinct cards from its full card list (mirrors rules.gd count_solutions()).
Exactly one such choice may form a symmetric square.

Ramp inside each block: candidates are ranked by near misses (non-solution
placements whose rows differ in exactly one mirrored cell pair). Fewer near misses
come first, so later levels in a block are the more deceptive ones.

Word pools are hand-curated: common words a general adult uses every day,
inoffensive, with no abbreviations, proper nouns or borderline words. Nothing is
read from a system dictionary. Names are hand-written.

Breather order (after the build, breather_order()): boards are reordered, never
changed. Difficulty = decoy cards + alternative valid squares among the cards + rare
letters (Q, X, Z, J, K, V count 1 each over all shown cards). Within each square-size
band, boards rise by that score (ties by name) with a breather at boards 9, 18, 27,
36, 45 and 54: a board scoring below the mean of the four before it and below the
board after it. Board 1 stays first when it is among the three easiest.

Default: print the complete games/word-square-studio/scripts/level_factory.gd to
stdout. --write: rewrite that factory file in place. The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/word-square-studio.py [--write]
"""
import json
import random
import sys
from collections import Counter
from itertools import permutations
from pathlib import Path

SEED = 20261129
COUNT = 60
FACTORY = Path(__file__).resolve().parents[2] / "games/word-square-studio/scripts/level_factory.gd"

# The six original 3x3 squares, levels 1..6 (level 4 replaced 2026-11-29 to cap word reuse).
# reference = 1-based card ids in row order.
SHIPPED = [
    {"name": "Cat in the Corner", "words": ["CAT", "TEN", "ARE"], "reference": [1, 3, 2]},
    {"name": "A Little Bat", "words": ["ARE", "BAT", "TEN"], "reference": [2, 1, 3]},
    {"name": "Red Car", "words": ["CAR", "ARE", "RED"], "reference": [1, 2, 3]},
    {"name": "Big Gem", "words": ["BIG", "GEM", "ICE"], "reference": [1, 3, 2]},  # replaces "One Bar": ARE was on 4 boards (QA L10)
    {"name": "Tiny Pig", "words": ["PIG", "GEM", "ICE"], "reference": [1, 3, 2]},
    {"name": "Sunlit Square", "words": ["USE", "SUN", "NET"], "reference": [2, 1, 3]},
]

# (size, cards) for generated levels, in blocks. Level numbers are 1-based.
BLOCKS = [
    (7, 11, 3, 3),
    (12, 20, 3, 4),
    (21, 30, 4, 4),
    (31, 45, 4, 5),
    (46, 60, 4, 6),
]

# Hand-curated pool of three-letter words a general adult uses every day.
POOL_3_TEXT = """
ADD AGE AID AIM AIR ALL ANY ARE ART ASK ATE BAR BAT BAY BED BIG BIN BIT BOW BOX BOY
BUG BUN BUS BUY CAN CAP CAR CAT COW CUP CUT DAY DEN DOG DOT DRY DUE EAR EAT EGG END
FAR FED FEW FIG FIT FIX FLY FOG FOR FOX FRY FUN FUR GEM GET GOT GUM GUT GUY HAD HAM
HAT HAY HEN HER HIM HIP HIS HIT HOG HOP HOT HOW HUB HUG HUM HUT ICE ICY INK INN ITS
JAM JAR JAW JET JOB JOG JOY JUG KEY KID KIT LAB LAD LAP LAW LAY LEG LET LID LIE LIP
LIT LOG LOT LOW MAD MAN MAP MAT MAY MEN MET MIX MOM MOP MUD MUG NAP NET NEW NOD NOT
NOW OAK OAR OAT ODD OFF OIL OLD ONE OUR OUT OWL OWN PAD PAN PAT PAW PAY PEA PEG PEN
PET PIE PIG PIN PIT POP POT PUP PUT RAG RAM RAN RAP RAT RAW RAY RED RIB RID RIM RIP
ROD ROW RUG RUN RUT SAD SAT SAW SAY SEA SEE SET SEW SHE SHY SIP SIR SIT SIX SKI SKY
SON SUN TAB TAG TAN TAP TAX TEA TEN THE TIE TIN TIP TOE TON TOP TOY TRY TUB TUG TWO
USE VAN VOW WAX WAY WEB WED WET WHO WHY WIN WON WOW YES YET YOU ZIP ZOO
"""

# Hand-curated pool of four-letter words a general adult uses every day.
POOL_4_TEXT = """ABLE ACHE AGED ALSO ARCH AREA ARMS ARMY ARTS AUNT AWAY BABY BACK BAIT BAKE
BALL BAND BANK BARE BARK BARN BASE BASH BATH BEAD BEAM BEAN BEAR BEAT BEEN
BEER BELL BELT BEND BEST BIKE BILL BIRD BITE BLOW BLUE BOAT BODY BOIL BOLD
BOLT BOND BONE BOOK BOOT BORN BOSS BOTH BOWL BUMP BURN BUSH BUSY CAKE CALL
CALM CAME CAMP CARD CARE CART CASE CASH CAST CAVE CELL CHAT CHEF CHIN CHIP
CHOP CITY CLAM CLAP CLAW CLAY CLIP CLUB CLUE COAL COAT CODE COIL COIN COLD
COME CONE COOK COOL COPY CORE CORK CORN COST COZY CRAB CREW CROW CUBE CURE
CUTE DAMP DARE DARK DATE DAWN DEAL DEAR DEBT DECK DEED DEEP DEER DESK DIAL
DICE DIET DIME DINE DIRT DISH DIVE DOCK DOLL DOME DONE DOOR DOVE DOWN DRAG
DRAW DREW DRIP DROP DRUM DUCK DUMP DUNE DUSK DUST DUTY EACH EARN EASE EAST
EASY EDGE EDIT ELSE ENVY EVEN EVER EXAM FACE FACT FADE FAIL FAIR FAKE FALL
FARM FAST FATE FEAR FEAT FEED FEEL FEET FELL FELT FILE FILL FILM FIND FINE
FIRE FIRM FISH FIST FIVE FLAG FLAT FLIP FLOW FOAM FOLD FOLK FOND FOOD FOOL
FOOT FORK FORM FORT FOUR FREE FROG FROM FUEL FULL FUND FUSE FUSS GAIN GALE
GAME GASP GATE GAVE GEAR GIFT GIRL GIVE GLAD GLOW GLUE GOAL GOAT GOLD GOLF
GONE GOOD GRAB GRAY GREW GRIN GRIP GROW GUST HAIL HAIR HALF HALL HALO HAND
HANG HARD HARM HAUL HAWK HAZE HEAD HEAL HEAP HEAR HEAT HELD HELP HERD HERE
HERO HIDE HIGH HIKE HILL HINT HIRE HIVE HOLD HOLE HOME HOOD HOOK HOOP HOPE
HORN HOUR HOWL HUGE HULL HUNG HUNK HUNT IDEA INCH IRON ISLE JACK JOIN JOKE
JUMP JUST KALE KEEL KEEP KEPT KICK KIND KING KISS KITE KNEE KNEW KNOT KNOW
LACE LACK LADY LAKE LAMB LAMP LAND LANE LAST LATE LAWN LAZY LEAD LEAF LEAK
LEAN LEAP LEFT LEND LESS LIFT LIKE LIMB LIME LINE LINK LION LIST LIVE LOAD
LOAF LOAN LOCK LOFT LONG LOOK LOOP LORD LOSE LOST LOUD LOVE LUCK LUMP LUNG
MADE MAIL MAIN MAKE MALE MALL MANE MANY MARK MASH MASK MASS MATE MAZE MEAL
MEAN MEAT MEET MELT MENU MESH MILD MILE MILK MILL MIND MINE MINT MISS MIST
MOAN MOLD MOLE MOOD MOON MOST MOVE MUST NAIL NAME NEAR NEAT NECK NEED NEST
NEWS NEXT NICE NINE NOSE NOTE OBEY ONCE ONLY OPEN OVAL OVEN OVER PACE PACK
PAGE PAID PAIL PAIN PAIR PALE PALM PANT PARK PART PASS PAST PATH PAVE PEAK
PEAR PEEK PEEL PICK PIER PILE PINE PINK PINT PIPE PLAN PLAY PLOT PLOW PLUG
PLUM POLE POLL POND POOL POOR PORK PORT POST POUR PRAY PULL PUMP PURE PUSH
QUIT RACE RAFT RAIL RAIN RAKE RAMP RANG RANK RARE RASH RATE RAVE READ REAL
REAR REED REIN RENT REST RICE RICH RIDE RIFT RING RIPE RISE ROAD ROAM ROAR
ROCK ROLE ROLL ROOF ROOM ROOT ROPE ROSE ROWS RULE RUNG RUSH RUST SAFE SAGE
SAID SAIL SALE SALT SAME SAND SANG SEAL SEAM SEAT SEED SEEK SEEM SELF SELL
SEND SENT SHED SHIP SHOE SHOP SHOT SHOW SHUT SICK SIDE SIGN SILK SING SINK
SIZE SKIN SKIP SLAB SLAM SLED SLIP SLOW SLUG SNAP SNIP SNOW SOAK SOAP SOAR
SOCK SOFA SOFT SOIL SOLD SOLE SOME SONG SOON SORT SOUL SOUP SPAN SPIN SPOT
STAR STAY STEM STEP STEW STIR STOP STUB SUCH SUIT SUNG SURE SURF SWAN SWAY
SWIM TACK TAIL TAKE TALE TALK TALL TAME TANK TAPE TASK TEAM TEAR TELL TEND
TENT TEST TEXT THAN THAT THEM THEN THEY THIN THIS TIDE TIDY TIED TILE TILT
TIME TINY TIRE TOIL TOLD TOLL TONE TOOK TOOL TORN TOSS TOWN TRAP TRAY TREE
TRIM TRIO TRIP TROT TRUE TUBE TUNA TUNE TURF TURN TWIG TWIN TYPE UNIT USED
VASE VAST VEIL VEST VIEW VINE VOTE WAGE WAIT WAKE WALK WALL WARM WARN WASH
WAVE WEAK WEAR WEED WEEK WEEP WELL WENT WEST WHAT WHEN WHIP WIDE WIFE WILD
WILL WIND WINE WING WINK WIRE WISE WISH WOKE WOLF WOOD WOOL WORD WORE WORK
WORM WRAP YARD YARN YAWN YEAR YELL YOUR ZERO ZONE
"""

# Original names in the game's tone, one per generated level (levels 7..60).
NAMES = [
    "Morning Post", "Quiet Corner", "Ferry Crossing", "Garden Gate", "Apple Orchard",
    "Winter Cabin", "Warm Kitchen", "Lighthouse Lane", "River Bend", "Copper Kettle",
    "Harvest Table", "Sleepy Harbor", "Cedar Path", "Bluebird Hill", "Paper Lantern",
    "Thimble Shop", "Tea Garden", "Evening Walk", "Honey Jar", "Stone Bridge",
    "Silver Spoon", "Pocket Watch", "Mossy Wall", "Garden Bench", "Sunny Porch",
    "Tall Ladder", "Glass Window", "Velvet Chair", "Woolen Blanket", "Pebble Beach",
    "Market Stall", "Clover Field", "Maple Leaf", "Lantern Hall", "Fishing Boat",
    "Ginger Cat", "Hay Wagon", "Quilt Corner", "Autumn Gate", "Hidden Garden",
    "Violet Tea", "Bright Morning", "Open Door", "Copper Coin", "Blue Harbor",
    "Soft Pillow", "Cozy Cottage", "Kite Field", "Wooden Bridge", "Mellow Meadow",
    "Lemon Tree", "Carrot Patch", "Acorn Trail", "Sparrow Yard", "Teapot Shelf",
    "Ribbon Knot", "Lilac Lane", "Pine Hollow", "Button Box", "Harbor Lights",
]

POOLS = {
    3: sorted(set(POOL_3_TEXT.split())),
    4: sorted(set(POOL_4_TEXT.split())),
}


def check_pools() -> None:
    for size, words in POOLS.items():
        for w in words:
            if len(w) != size or w != w.upper() or not w.isalpha():
                raise SystemExit("pool entry is not a %d-letter capital word: %s" % (size, w))


def is_square(rows: tuple) -> bool:
    """True when row n equals column n for every n (rules.gd complete())."""
    n = len(rows)
    return all(rows[r][c] == rows[c][r] for r in range(n) for c in range(n))


def mismatch_pairs(rows: tuple) -> int:
    n = len(rows)
    return sum(1 for i in range(n) for j in range(i + 1, n) if rows[i][j] != rows[j][i])


def placements(cards: list, size: int) -> list:
    """Every ordered choice of `size` distinct cards that forms a symmetric square."""
    return [p for p in permutations(cards, size) if is_square(p)]


def near_misses(cards: list, size: int) -> tuple:
    """(near-miss count, total mismatched pairs) over all non-solution placements."""
    near = 0
    total = 0
    for p in permutations(cards, size):
        if is_square(p):
            continue
        m = mismatch_pairs(p)
        total += m
        if m == 1:
            near += 1
    return near, total


def squares(pool: list, size: int) -> list:
    """Every symmetric size x size square built from distinct pool words (ordered tuples)."""
    by_prefix = {}
    for w in pool:
        for k in range(size):
            by_prefix.setdefault(w[:k], []).append(w)
    out = []

    def extend(rows: list) -> None:
        k = len(rows)
        if k == size:
            out.append(tuple(rows))
            return
        # Row k must start with column k of the rows already placed.
        prefix = "".join(rows[j][k] for j in range(k))
        for w in by_prefix.get(prefix, []):
            if w not in rows:
                extend(rows + [w])

    extend([])
    return out


def check_level(level: dict, size: int, cards_count: int, pool_set: set) -> None:
    words = level["words"]
    ref = level["reference"]
    name = level["name"]
    if len(words) != cards_count or len(set(words)) != cards_count:
        raise SystemExit("level %s: needs %d different cards" % (name, cards_count))
    if len(ref) != size or len(set(ref)) != size:
        raise SystemExit("level %s: reference needs %d distinct cards" % (name, size))
    for w in words:
        if len(w) != size or w not in pool_set:
            raise SystemExit("level %s: card %s is outside the %d-letter pool" % (name, w, size))
    rows = tuple(words[r - 1] for r in ref)
    if not is_square(rows):
        raise SystemExit("level %s: reference is not a symmetric square" % name)
    found = placements(words, size)
    if len(found) != 1:
        raise SystemExit("level %s: %d solutions, need exactly 1" % (name, len(found)))


# No word may appear on more than this many levels (decoys included; QA L10).
REUSE_CAP = 3


def card_free(word: str, size: int, usage: Counter) -> bool:
    return usage[word] < REUSE_CAP


def outward(target: int, n: int):
    """Indices nearest to target first, so picks stay spread along the ramp."""
    yield target
    for d in range(1, n):
        for j in (target + d, target - d):
            if 0 <= j < n:
                yield j


def build_block(size: int, cards_count: int, need: int, rng: random.Random, used: set,
                usage: Counter, second_rows: set) -> list:
    pool = POOLS[size]
    decoys = cards_count - size
    bases = squares(pool, size)
    rng.shuffle(bases)
    found = []
    seen = set()
    for base in bases:
        key = tuple(sorted(base))
        if key in used or key in seen:
            continue
        if not all(card_free(w, size, usage) for w in base):
            continue
        if size == 4 and base[1] in second_rows:
            continue
        seen.add(key)
        if decoys == 0:
            cards = list(base)
            if len(placements(cards, size)) == 1:
                found.append((base, cards))
        else:
            extras = [w for w in pool if w not in base and card_free(w, size, usage)]
            for _ in range(200):
                if len(extras) < decoys:
                    break
                cards = list(base) + rng.sample(extras, decoys)
                if len(placements(cards, size)) == 1:
                    found.append((base, cards))
                    break
        if len(found) >= need * 30:
            break
    scored = []
    for base, cards in found:
        near, total = near_misses(cards, size)
        scored.append(((near, -total), base, cards))
    scored.sort(key=lambda item: item[0])
    n = len(scored)
    if n < need:
        raise SystemExit("only %d squares for size %d with %d cards, need %d"
                         % (n, size, cards_count, need))
    out = []
    taken = set()
    for i in range(need):
        target = round(i * (n - 1) / (need - 1)) if need > 1 else 0
        for j in outward(target, n):
            if j in taken:
                continue
            _, base, cards = scored[j]
            # Usage and second rows change as picks are made, so re-check each pick.
            if not all(card_free(w, size, usage) for w in cards):
                continue
            if size == 4 and base[1] in second_rows:
                continue
            taken.add(j)
            shown = list(cards)
            rng.shuffle(shown)
            out.append({"words": shown, "reference": [shown.index(w) + 1 for w in base]})
            used.add(tuple(sorted(base)))
            usage.update(cards)
            if size == 4:
                second_rows.add(base[1])
            break
        else:
            raise SystemExit("no pick left for size %d block (need %d)" % (size, need))
    return out


def build_levels() -> list:
    check_pools()
    rng = random.Random(SEED)
    pool_sets = {size: set(words) for size, words in POOLS.items()}
    for s in SHIPPED:
        check_level(s, 3, len(s["words"]), pool_sets[3])
    used = {tuple(sorted(s["words"])) for s in SHIPPED}
    usage = Counter()
    for s in SHIPPED:
        usage.update(s["words"])
    second_rows = set()

    levels = [dict(s) for s in SHIPPED]
    name_iter = iter(NAMES)
    for first, last, size, cards_count in BLOCKS:
        need = last - first + 1
        block = build_block(size, cards_count, need, rng, used, usage, second_rows)
        for item in block:
            level = {"name": next(name_iter), "words": item["words"], "reference": item["reference"]}
            check_level(level, size, cards_count, pool_sets[size])
            levels.append(level)

    if len(levels) != COUNT:
        raise SystemExit("expected %d levels, got %d" % (COUNT, len(levels)))
    seen_names = set()
    seen_cards = set()
    for level in levels:
        if level["name"] in seen_names:
            raise SystemExit("duplicate name " + level["name"])
        seen_names.add(level["name"])
        key = (len(level["words"][0]), tuple(sorted(level["words"])))
        if key in seen_cards:
            raise SystemExit("duplicate level " + str(key))
        seen_cards.add(key)
    # Reuse cap and second-row rule, proven over the final levels.
    counts = Counter(w for level in levels for w in level["words"])
    if max(counts.values()) > REUSE_CAP:
        raise SystemExit("word reused more than %d times: %s" % (
            REUSE_CAP, sorted(w for w, n in counts.items() if n > REUSE_CAP)))
    seconds = [level["words"][level["reference"][1] - 1] for level in levels[20:]]
    if len(set(seconds)) != len(seconds):
        raise SystemExit("two 4x4 levels share a second row")
    print("max four-letter reuse: %d; distinct second rows: %d" % (max(counts.values()), len(set(seconds))),
          file=sys.stderr)
    return levels


RARE_LETTERS = "QXZJKV"
# 1-based board numbers that must be breathers (windows 8-10, 17-19, 26-28, 35-37, 44-46, 53-55).
BREATHERS = [9, 18, 27, 36, 45, 54]


def difficulty(level: dict) -> int:
    """Decoy cards + alternative valid squares among the cards + rare letters."""
    cards = level["words"]
    size = len(cards[0])
    decoys = len(cards) - size
    alternatives = len(placements(cards, size)) - 1
    rare = sum(1 for w in cards for ch in w if ch in RARE_LETTERS)
    return decoys + alternatives + rare


def _band_order(band: list, scores: list, levels: list, breathers: list, pin) -> list:
    """Lowest-score-first depth-first order of one size band with breather constraints.

    Candidates are tried by (score, name), so the order rises as far as the breather
    rule allows. A breather at local position b (1-based) must score below the mean of
    the four boards before it and below the board after it.
    """
    cand = sorted(band, key=lambda i: (scores[i], levels[i]["name"]))
    seq: list = []
    used: set = set()

    def fits() -> bool:
        for b in breathers:
            if b >= 5 and len(seq) > b:
                s = scores[seq[b - 1]]
                before = sum(scores[seq[k]] for k in range(b - 5, b - 1))
                if not (4 * s < before and s < scores[seq[b]]):
                    return False
        return True

    def search() -> bool:
        if len(seq) == len(band):
            return True
        for i in cand:
            if i in used or (not seq and pin is not None and i != pin):
                continue
            used.add(i)
            seq.append(i)
            if fits() and search():
                return True
            seq.pop()
            used.discard(i)
        return False

    if not search():
        raise SystemExit("no breather order fits a band of %d boards" % len(band))
    return seq


def breather_order(levels: list) -> list:
    """Pure: return the same boards in breather order, bands kept in ascending size."""
    scores = [difficulty(level) for level in levels]
    board_one_easy = scores[0] <= sorted(scores)[2]
    order: list = []
    start = 0
    while start < len(levels):
        size = len(levels[start]["words"][0])
        end = start
        while end < len(levels) and len(levels[end]["words"][0]) == size:
            end += 1
        local = [g - start for g in BREATHERS if start < g <= end]
        pin = 0 if start == 0 and board_one_easy else None
        order += _band_order(list(range(start, end)), scores, levels, local, pin)
        start = end
    return [dict(levels[i]) for i in order]


def gd_level(level: dict) -> str:
    return "\t{\"name\":%s,\"words\":[%s],\"reference\":[%s]}" % (
        json.dumps(level["name"]),
        ",".join(json.dumps(w) for w in level["words"]),
        ",".join(str(r) for r in level["reference"]),
    )


FACTORY_TEMPLATE = """extends RefCounted
## Original word-square arrangements: 3x3 levels 1-20 and 4x4 levels 21-60.
## Some levels show a card that is not needed. Size is the length of each card.
## Generated by tools/levelgen/word-square-studio.py; do not edit by hand.
const COUNT:int=%(count)d
const FIXTURES:Array=[
%(fixtures)s
]
static func make(index:int)->Dictionary:
    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    var words:Array=x["words"].duplicate()
    return {"name":x["name"],"size":str(words[0]).length(),"words":words}
static func reference_solution(index:int)->Array:
    return FIXTURES[clampi(index,0,COUNT-1)]["reference"].duplicate()
"""


def render(levels: list) -> str:
    fixtures = ",\n".join(gd_level(level) for level in levels)
    return FACTORY_TEMPLATE % {"count": COUNT, "fixtures": fixtures}


def main(argv: list) -> None:
    levels = build_levels()
    levels = breather_order(levels)
    scores = [difficulty(level) for level in levels]
    print("breathers: " + ", ".join("%d (score %d)" % (b, scores[b - 1]) for b in BREATHERS),
          file=sys.stderr)
    text = render(levels)
    if "--write" in argv:
        FACTORY.write_text(text, encoding="utf-8")
        print("wrote %s" % FACTORY, file=sys.stderr)
    else:
        sys.stdout.write(text)
    print("pools: %d three-letter, %d four-letter words; levels=%d"
          % (len(POOLS[3]), len(POOLS[4]), len(levels)), file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1:])
