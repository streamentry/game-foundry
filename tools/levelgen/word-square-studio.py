#!/usr/bin/env python3
"""Word Square Studio level generator, planner and verifier (Python 3 stdlib only, fixed seed).

Boards 1..81 are 3x3 squares (3 to 6 cards); boards 82..190 are 4x4 squares (4 to 6
cards). A board is solved when its rows (chosen from the cards, each card at most once)
read as a symmetric word square: row n equals column n. This is the rule in
games/word-square-studio/scripts/rules.gd complete().

Uniqueness: every board is proven by exhaustive search over all ordered choices of
`size` distinct cards from its full card list (mirrors rules.gd count_solutions()).
Exactly one such choice may form a symmetric square.

Ideas: a board's idea tags are computed from its data by the same rules as ideas_in()
in games/word-square-studio/scripts/level_plan.gd. The planner introduces one idea at a
time at the boards listed in INTROS. Ideas arrive at most MAX_GAP boards apart, and the
last one is at or after board COUNT - MAX_GAP.

Breathers: boards in BREATHERS score below the mean of the four boards before them and
below the board after them (same band). Board 1 is Cat in the Corner, with no ideas.

Other checks: word reuse cap (every shown card), no two boards with the same card set or
the same square under the eight symmetries, distinct second rows in 4x4, and no
blocklisted card.

Word pools are hand-curated: common words a general adult uses every day,
inoffensive, with no abbreviations, proper nouns or borderline words. Nothing is
read from a system dictionary. Names are generated from curated word lists.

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
COUNT = 190
THREE_BOARDS = 81  # boards 1..81 are 3x3, boards 82..190 are 4x4
MAX_GAP = 12
REUSE_CAP = 3  # no word on more than this many boards (every shown card counts)
RARE_LETTERS = "QXZJKV"
BLOCKLIST = ["ASS", "DAMN", "HELL", "CRAP", "PISS", "SHIT", "FUCK", "DICK",
             "COCK", "SLUT", "BITCH", "RAPE", "NAZI", "SEXY", "NUDE", "KILL",
             "DUDE", "GUY", "GUYS", "YEAH", "SWOT", "LIAR", "LEER", "COPS", "GODS", "AMEN", "BOT"]
FACTORY = Path(__file__).resolve().parents[2] / "games/word-square-studio/scripts/level_factory.gd"

# The six original 3x3 squares (kept verbatim). reference = 1-based card ids in row order.
SHIPPED = [
    {"name": "Cat in the Corner", "words": ["CAT", "TEN", "ARE"], "reference": [1, 3, 2]},
    {"name": "A Little Bat", "words": ["ARE", "BAT", "TEN"], "reference": [2, 1, 3]},
    {"name": "Red Car", "words": ["CAR", "ARE", "RED"], "reference": [1, 2, 3]},
    {"name": "Big Gem", "words": ["BIG", "GEM", "ICE"], "reference": [1, 3, 2]},  # replaces "One Bar": ARE was on 4 boards (QA L10)
    {"name": "Tiny Pig", "words": ["PIG", "GEM", "ICE"], "reference": [1, 3, 2]},
    {"name": "Sunlit Square", "words": ["USE", "SUN", "NET"], "reference": [2, 1, 3]},
]
PINNED_NAME = "Cat in the Corner"  # board 1 is the shipped square with no ideas

# Boards that must be breathers. 80 stands in for 81, the last 3x3 board, so that
# the window 80-82 keeps its four boards before it in the same band.
BREATHERS = [9, 18, 27, 36, 45, 54, 63, 72, 80,
             90, 99, 108, 117, 126, 135, 144, 153, 162, 171, 180, 189]
BREATHER_SET = set(BREATHERS)

# (board, idea): the one idea a board adds for the first time. Gaps are 12 or less.
INTROS = [
    (3, "decoy_1"), (15, "double_letter"), (27, "shared_end"), (39, "rare_Z"),
    (50, "decoy_3"), (62, "decoy_2"), (74, "shared_start"),
    (82, "size4"), (94, "answer_double"), (106, "diag_repeat"), (118, "rare_J"),
    (130, "rare_K"), (142, "decoy_top"), (154, "rare_V"), (166, "rare_X"),
    (178, "rare_Q"),
]
INTRO_AT = dict(INTROS)

IDEA_NAMES = {
    "size4": "4x4 squares",
    "decoy_1": "one spare card",
    "decoy_2": "two spare cards",
    "decoy_3": "three spare cards",
    "decoy_top": "a spare card that starts like the top row",
    "double_letter": "a word with a double letter",
    "diag_repeat": "a repeated letter on the diagonal",
    "answer_double": "a double letter in the answer",
    "shared_start": "two cards that start with the same letter",
    "shared_end": "two cards that end with the same letter",
    "rare_J": "the letter J",
    "rare_K": "the letter K",
    "rare_Q": "the letter Q",
    "rare_V": "the letter V",
    "rare_X": "the letter X",
    "rare_Z": "the letter Z",
}

# Hand-curated pool of three-letter words a general adult uses every day.
POOL_3_TEXT = """
ACE ADD ADS AGE AID AIL AIM AIR ALL ANY APE APT ARE ARK ARM ART ASH ASK ATE AWE AXE
BAD BAN BAR BAT BAY BED BEE BEG BET BIG BIN BIT BOG BOW BOX BOY BUD BUG BUN BUS BUT
BUY CAB CAN CAP CAR CAT COD COG COP COT COW COY CRY CUB CUE CUP CUT DAY DEN DEW DIG
DIM DIP DOE DOG DOT DRY DUE DUG DUO EAR EAT EBB EGG ELF ELK ELM END EYE FAN FAR FAT
FAX FED FEE FEW FIG FIN FIR FIT FIX FLY FOG FOR FOX FRY FUN FUR GAP GAS GEL GEM GET
GIN GOT GUM GUT GYM HAD HAM HAS HAT HAY HEM HEN HER HEW HID HIM HIP HIS HIT HOE HOG
HOP HOT HOW HUB HUE HUG HUM HUT ICE ICY INK INN ITS IVY JAM JAR JAW JET JOB JOG JOT
JOY JUG KEG KEY KID KIT LAB LAD LAP LAW LAY LEG LET LID LIE LIP LIT LOG LOT LOW MAD
MAN MAP MAT MAY MEN MET MIX MOM MOO MOP MOW MUD MUG NAP NET NEW NIP NOD NOT NOW OAK
OAR OAT ODD OFF OIL OLD ONE OUR OUT OWE OWL OWN PAD PAL PAN PAT PAW PAY PEA PEG PEN
PET PIE PIG PIN PIT POP POT PUB PUN PUP PUT RAG RAM RAN RAP RAT RAW RAY RED RIB RID
RIG RIM RIP ROD ROE ROT ROW RUB RUG RUM RUN RUT RYE SAD SAT SAW SAY SEA SEE SET SEW
SHE SHY SIP SIR SIT SIX SKI SKY SLY SON SOY SPY SUB SUM SUN TAB TAG TAN TAP TAX TEA
TEN THE TIE TIN TIP TOE TON TOP TOT TOW TOY TRY TUB TUG TWO USE VAN VET VOW WAG WAR
WAX WAY WEB WED WET WHO WHY WIG WIN WOK WON WOW YAK YAM YEN YES YET YOU ZIP ZOO
"""

# Hand-curated pool of four-letter words a general adult uses every day.
POOL_4_TEXT = """
ABLE ACHE AGED ALSO ARCH AREA ARMS ARMY ARTS AUNT AWAY BABY BACK BAIT BAKE BALL BAND
BANK BARE BARK BARN BASE BASH BATH BEAD BEAM BEAN BEAR BEAT BEEN BEER BELL BELT BEND
BEST BIKE BILL BIRD BITE BLOW BLUE BOAT BODY BOIL BOLD BOLT BOND BONE BOOK BOOT BORN
BOSS BOTH BOWL BUMP BURN BUSH BUSY CAKE CALL CALM CAME CAMP CARD CARE CART CASE CASH
CAST CAVE CELL CHAT CHEF CHIN CHIP CHOP CITY CLAM CLAP CLAW CLAY CLIP CLUB CLUE COAL
COAT CODE COIL COIN COLD COME CONE COOK COOL COPY CORE CORK CORN COST COZY CRAB CREW
CROW CUBE CURE CUTE DAMP DARE DARK DATE DAWN DEAL DEAR DEBT DECK DEED DEEP DEER DESK
DIAL DICE DIET DIME DINE DIRT DISH DIVE DOCK DOLL DOME DONE DOOR DOVE DOWN DRAG DRAW
DREW DRIP DROP DRUM DUCK DUMP DUNE DUSK DUST DUTY EACH EARN EASE EAST EASY EDGE EDIT
ELSE ENVY EVEN EVER EXAM FACE FACT FADE FAIL FAIR FAKE FALL FARM FAST FATE FEAR FEAT
FEED FEEL FEET FELL FELT FILE FILL FILM FIND FINE FIRE FIRM FISH FIST FIVE FLAG FLAT
FLIP FLOW FOAM FOLD FOLK FOND FOOD FOOL FOOT FORK FORM FORT FOUR FREE FROG FROM FUEL
FULL FUND FUSE FUSS GAIN GALE GAME GASP GATE GAVE GEAR GIFT GIRL GIVE GLAD GLOW GLUE
GOAL GOAT GOLD GOLF GONE GOOD GRAB GRAY GREW GRIN GRIP GROW GUST HAIL HAIR HALF HALL
HALO HAND HANG HARD HARM HAUL HAWK HAZE HEAD HEAL HEAP HEAR HEAT HELD HELP HERD HERE
HERO HIDE HIGH HIKE HILL HINT HIRE HIVE HOLD HOLE HOME HOOD HOOK HOOP HOPE HORN HOUR
HOWL HUGE HULL HUNG HUNK HUNT IDEA INCH IRON ISLE JACK JOIN JOKE JUMP JUST KALE KEEL
KEEP KEPT KICK KIND KING KISS KITE KNEE KNEW KNOT KNOW LACE LACK LADY LAKE LAMB LAMP
LAND LANE LAST LATE LAWN LAZY LEAD LEAF LEAK LEAN LEAP LEFT LEND LESS LIFT LIKE LIMB
LIME LINE LINK LION LIST LIVE LOAD LOAF LOAN LOCK LOFT LONG LOOK LOOP LORD LOSE LOST
LOUD LOVE LUCK LUMP LUNG MADE MAIL MAIN MAKE MALE MALL MANE MANY MARK MASH MASK MASS
MATE MAZE MEAL MEAN MEAT MEET MELT MENU MESH MILD MILE MILK MILL MIND MINE MINT MISS
MIST MOAN MOLD MOLE MOOD MOON MOST MOVE MUST NAIL NAME NEAR NEAT NECK NEED NEST NEWS
NEXT NICE NINE NOSE NOTE OBEY ONCE ONLY OPEN OVAL OVEN OVER PACE PACK PAGE PAID PAIL
PAIN PAIR PALE PALM PANT PARK PART PASS PAST PATH PAVE PEAK PEAR PEEK PEEL PICK PIER
PILE PINE PINK PINT PIPE PLAN PLAY PLOT PLOW PLUG PLUM POLE POLL POND POOL POOR PORK
PORT POST POUR PRAY PULL PUMP PURE PUSH QUIT RACE RAFT RAIN RAKE RAMP RANG RANK RARE
RASH RATE RAVE READ REAL REAR REED REIN RENT REST RICE RICH RIDE RIFT RING RIPE RISE
ROAD ROAM ROAR ROCK ROLE ROLL ROOF ROOM ROOT ROPE ROSE ROWS RULE RUNG RUSH RUST SAFE
SAGE SAID SAIL SALE SALT SAME SAND SANG SEAL SEAM SEAT SEED SEEK SEEM SELF SELL SEND
SENT SHED SHIP SHOE SHOP SHOT SHOW SHUT SICK SIDE SIGN SILK SING SINK SIZE SKIN SKIP
SLAB SLAM SLED SLIP SLOW SLUG SNAP SNIP SNOW SOAK SOAP SOAR SOCK SOFA SOFT SOIL SOLD
SOLE SOME SONG SOON SORT SOUL SOUP SPAN SPIN SPOT STAR STAY STEM STEP STEW STIR STOP
STUB SUCH SUIT SUNG SURE SURF SWAN SWAY SWIM TACK TAIL TAKE TALE TALK TALL TAME TANK
TAPE TASK TEAM TEAR TELL TEND TENT TEST TEXT THAN THAT THEM THEN THEY THIN THIS TIDE
TIDY TIED TILE TILT TIME TINY TIRE TOIL TOLD TOLL TONE TOOK TOOL TORN TOSS TOWN TRAP
TRAY TREE TRIM TRIO TRIP TROT TRUE TUBE TUNA TUNE TURF TURN TWIG TWIN TYPE UNIT USED
VASE VAST VEIL VEST VIEW VINE VOTE WAGE WAIT WAKE WALK WALL WARM WARN WASH WAVE WEAK
WEAR WEED WEEK WEEP WELL WENT WEST WHAT WHEN WHIP WIDE WIFE WILD WILL WIND WINE WING
WINK WIRE WISE WISH WOKE WOLF WOOD WOOL WORD WORE WORK WORM WRAP YARD YARN YAWN YEAR
YELL YOUR ZERO ZONE
"""

# More common four-letter words (added in round L5 so that 4x4 boards have enough distinct
# second rows; checked: no blocklisted word, no proper nouns, no abbreviations).
POOL_4_EXTRA_TEXT = """
ACRE ACTS ADDS ALES ALLY ANTS APES ARCS ARID ATOM AUTO AVID AXES AXIS BAGS BALM BANG
BARS BEAK BEEP BEGS BIDS BLIP BLOB BLOC BLOG BLOT BOAR BOGS BOOM BOOS BOUT BRAN BREW
BRIM BROW BUDS BUGS BULB BULK BULL BUNK BUNS BURP BUST BUZZ CABS CAFE CAGE CALF CANE
CANS CAPE CARP CARS CASK CATS CHAP CHEW CHUG CITE CLAD CLAN CLOT COAX COBS COLA COMB
COPE CORD COTS COUP COVE COWS CRAM CRIB CUBS CUPS CURB CURL CURT DAIS DAME DANK DARN
DART DASH DAUB DAZE DEFT DEMO DENS DENT DEWS DIGS DIMS DIPS DISC DOES DOLE DOSE DOTS
DOZE DRAB DUAL DUEL DUES DUKE DULL DUNK DUOS DYES EAVE EBBS ECHO EELS EGGS EGOS ELMS
EMIT ENDS EPIC ERAS ERRS EXIT EYED EYES FADS FANS FARE FAWN FEES FEND FERN FEUD FIBS
FIGS FINS FIRS FIZZ FLAK FLAP FLAW FLEA FLED FLEW FLEX FLIT FLOP FLUE FOAL FOES FOGS
FOIL FONT FOUL FOXY FRAY FRET FUME FUNK GABS GALA GANG GAPE GARB GAZE GEMS GERM GILD
GILL GINS GLEE GLIB GLOB GLUM GNAT GOES GOOF GORE GOWN GRAM GRID GRIM GRIT GROG GULF
GULP GUMS GUSH HALT HAMS HARP HASH HATE HAVE HAZY HEEL HEFT HELM HEMP HERB HERS HILT
HIND HIPS HOAX HOLY HONE HOOF HOPS HOSE HOST HUED HUFF HUGS HYMN ICON IDLE IDOL INTO
IRIS JADE JAIL JAMS JAZZ JEAN JEER JILT JINX JOBS JOLT JOTS JUGS JUNK JURY KEGS KELP
KILN KNOB LAID LAIR LAPS LARK LASS LAVA LEEK LENS LENT LEST LEVY LIDS LIEU LIFE LIMP
LOBE LONE LOOM LOON LORE LOSS LURE LURK LUSH LYRE MACE MALT MARE MATH MEAD MEEK MEMO
MERE MESS MICE MIME MIRE MOAT MOCK MODE MOOR MOPE MORE MOSS MOTH MUDS MUFF MULE MUSE
MUSH MUSK MUTE MYTH NAVY NEON NEWT NODE NOOK NORM NOSY NUTS OAKS OARS OATH OATS OBOE
OMEN OPAL OPTS ORAL OWED OWLS OWNS PACT PADS PALS PANE PANS PATS PEAS PEAT PECK PEEP
PERK PEST PIES PIGS PILL PINS PITS PLEA PLOD PLOP PLOY PLUS POEM POKE PONY POSE POUT
PREY PROD PROM PROP PUBS PUFF PULP PUNT PUPS RACK RAGE RAID RANT RAZE REEF RELY REND
RIBS RIFE RIND RINK RIOT RISK ROBE ROBS RODE ROOK ROTE ROUT ROVE RUDE RUGS RUIN RUMP
RUNE RUNT RUSE RUTS SACK SAGA SANE SASH SAVE SCAR SEAS SECT SEEN SEES SEWN SHIN SHOO
SHUN SIGH SILO SILT SIRE SITE SKIM SLAP SLIM SLOT SMOG SNAG SNUG SOBS SODA SOLO SOOT
SOUR SOWN SPAT SPEW SPUD SPUN STOW STUD STUN SWAB SWAP SWAT SWIG TACO TAGS TAPS TARP
TART TAUT TEAK TEAL TEAS TEES TEMP TERM THAW THUD TICK TILL TOAD TOMB TONS TORE TOTE
TOUR TRAM TROD TUBA TUCK TUFT TUSK UGLY UNDO UPON URGE USER VANE VARY VEAL VEIN VENT
VERB VERY VIAL VILE VOID VOLT WADE WAFT WAGS WAIL WAND WARD WARP WARY WAXY WHIM WHOM
WICK WILT WIPE WITH WREN YANK YOGA YOLK ZANY ZEAL ZEST ZINC ZOOM
"""

ADJECTIVES = ["Quiet", "Gentle", "Golden", "Silver", "Copper", "Morning", "Evening", "Sunny",
              "Misty", "Mossy", "Warm", "Cozy", "Little", "Tall", "Bright", "Soft", "Hidden",
              "Sleepy", "Blue", "Green", "Amber", "Violet", "Ivory", "Velvet", "Honey",
              "Lemon", "Pine", "Maple", "Brass", "Rustic"]
NOUNS = ["Lantern", "Kettle", "Harbor", "Meadow", "Orchard", "Bridge", "Lane", "Garden",
         "Window", "Cottage", "Path", "Hill", "Brook", "Barn", "Gate", "Table", "Shelf",
         "Basket", "Boat", "Kite", "Bench", "Porch", "Pond", "Field", "Hearth", "Quilt",
         "Teapot", "Spoon", "Button", "Thimble", "Ribbon", "Pebble", "Clover", "Willow",
         "Acorn", "Sparrow", "Robin", "Tulip", "Poppy", "Lily"]

POOLS = {
    3: sorted(set(POOL_3_TEXT.split())),
    4: sorted(set((POOL_4_TEXT + POOL_4_EXTRA_TEXT).split())),
}


def check_pools() -> None:
    for size, words in POOLS.items():
        for w in words:
            if len(w) != size or w != w.upper() or not w.isalpha():
                raise SystemExit("pool entry is not a %d-letter capital word: %s" % (size, w))
            if w in BLOCKLIST or w[::-1] in BLOCKLIST:
                raise SystemExit("blocklisted pool word: " + w)


def is_square(rows: tuple) -> bool:
    """True when row n equals column n for every n (rules.gd complete())."""
    n = len(rows)
    return all(rows[r][c] == rows[c][r] for r in range(n) for c in range(n))


def unique_placement(cards: list, size: int) -> bool:
    """True when exactly one ordered choice of `size` cards forms a symmetric square."""
    found = 0
    for p in permutations(cards, size):
        if is_square(p):
            found += 1
            if found > 1:
                return False
    return found == 1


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


def _maps(r: int, c: int, last: int) -> list:
    return [(r, c), (c, last - r), (last - r, last - c), (last - c, r),
            (r, last - c), (last - r, c), (c, r), (last - c, last - r)]


def square_key(rows: tuple) -> str:
    """Smallest row-set key over the eight symmetries (port of tests/test_level_symmetry.gd)."""
    n = len(rows)
    last = n - 1
    cells = [rows[r][c] for r in range(n) for c in range(n)]
    best = None
    for t in range(8):
        out = [""] * (n * n)
        for i in range(n * n):
            r, c = divmod(i, n)
            mr, mc = _maps(r, c, last)[t]
            out[mr * n + mc] = cells[i]
        key = ",".join(sorted("".join(out[r * n + c] for c in range(n)) for r in range(n)))
        if best is None or key < best:
            best = key
    return best


def ideas_of(words: list, size: int, rows: list) -> frozenset:
    """Idea tags of one board. Must match ideas_in() in scripts/level_plan.gd."""
    solution = set(rows)
    decoys = [w for w in words if w not in solution]
    tags = set()
    if size == 4:
        tags.add("size4")
    spare = len(words) - size
    if 1 <= spare <= 3:
        tags.add("decoy_%d" % spare)
    if any(w[0] == rows[0][0] for w in decoys):
        tags.add("decoy_top")
    if any(w[i] == w[i + 1] for w in words for i in range(len(w) - 1)):
        tags.add("double_letter")
    if any(w[i] == w[i + 1] for w in rows for i in range(len(w) - 1)):
        tags.add("answer_double")
    diag = "".join(rows[i][i] for i in range(size))
    if len(set(diag)) < size:
        tags.add("diag_repeat")
    if len({w[0] for w in words}) < len(words):
        tags.add("shared_start")
    if len({w[-1] for w in words}) < len(words):
        tags.add("shared_end")
    for ch in RARE_LETTERS:
        if any(ch in w for w in words):
            tags.add("rare_" + ch)
    return frozenset(tags)


def difficulty(words: list, size: int) -> int:
    """Decoy cards + rare letters over all shown cards (alternative squares are 0: unique)."""
    rare = sum(1 for w in words for ch in w if ch in RARE_LETTERS)
    return (len(words) - size) + rare


def candidate(size: int, rows: tuple, shown: list, name: str = "") -> dict:
    words = list(shown)
    return {
        "name": name,
        "size": size,
        "words": words,
        "reference": [words.index(w) + 1 for w in rows],
        "rows": list(rows),
        "tags": ideas_of(words, size, list(rows)),
        "score": difficulty(words, size),
        "cards_key": (size, tuple(sorted(words))),
        "sym": square_key(rows),
        "second": rows[1],
    }


def generate(size: int, max_decoys: int, rng: random.Random, base_limit: int, tries: int) -> list:
    """Candidate boards: every base square (or a sample) with 0..max_decoys spare cards."""
    pool = POOLS[size]
    bases = squares(pool, size)
    rng.shuffle(bases)
    out = []
    for base in bases[:base_limit]:
        extras = [w for w in pool if w not in base]
        for d in range(max_decoys + 1):
            for _ in range(1 if d == 0 else tries):
                cards = list(base) + (rng.sample(extras, d) if d else [])
                if unique_placement(cards, size):
                    shown = cards[:]
                    rng.shuffle(shown)
                    out.append(candidate(size, base, shown))
                    break
    return out


def target_score(p: int) -> int:
    """Gentle rise: 0 to 3 across the 3x3 boards, 1 to 5 across the 4x4 boards.
    From the first spare-card board to the first breather (boards 3 to 8) the target is at
    least 1, so the breather at board 9 has something to score below."""
    if p <= THREE_BOARDS:
        base = round(3 * (p - 1) / (THREE_BOARDS - 1))
        return max(base, 1) if 3 <= p <= 8 else base
    return round(1 + 4 * (p - THREE_BOARDS - 1) / (COUNT - THREE_BOARDS - 1))


def plan_once(pools: dict, rng: random.Random):
    """One greedy pass over positions 1..COUNT. Returns the ordered boards, or None."""
    shuffled = {s: rng.sample(v, len(v)) for s, v in pools.items()}
    seen = set()
    used_cards = set()
    used_sym = set()
    seconds = set()
    usage = Counter()
    seq = []
    for p in range(1, COUNT + 1):
        size = 3 if p <= THREE_BOARDS else 4
        prev = seq[-1] if seq else None
        breather = p in BREATHER_SET
        target = max(0, target_score(p) - 2) if breather else target_score(p)
        need = INTRO_AT.get(p)
        best = None
        best_pen = None
        for c in shuffled[size]:
            if p == 1 and c["name"] != PINNED_NAME:
                continue
            if c["cards_key"] in used_cards or c["sym"] in used_sym:
                continue
            if size == 4 and c["second"] in seconds:
                continue
            if any(usage[w] >= REUSE_CAP for w in c["words"]):
                continue
            new = c["tags"] - seen
            if need is None:
                if new:
                    continue
            elif new != {need}:
                continue
            if prev is not None:
                if len(set(c["words"]) & set(prev["words"])) > 1:
                    continue
                if prev["breather"] and c["score"] <= prev["score"]:
                    continue
            if breather:
                if len(seq) < 4 or 4 * c["score"] >= sum(x["score"] for x in seq[-4:]):
                    continue
            pen = (abs(c["score"] - target), sum(usage[w] for w in c["words"]))
            if best is None or pen < best_pen:
                best, best_pen = c, pen
        if best is None:
            return None
        seq.append(dict(best, breather=breather, board=p))
        seen |= best["tags"]
        used_cards.add(best["cards_key"])
        used_sym.add(best["sym"])
        usage.update(best["words"])
        if size == 4:
            seconds.add(best["second"])
    return seq


def plan(pools: dict) -> list:
    for attempt in range(200):
        seq = plan_once(pools, random.Random(SEED + attempt))
        if seq is not None:
            return seq
    raise SystemExit("no plan found in 200 attempts")


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Brass Path", "Little Bridge", "Sleepy Boat", "Gentle Kettle", "Lemon Sparrow",
    "Pine Brook", "Morning Tulip", "Velvet Quilt", "Cozy Lantern", "Tall Poppy",
    "Evening Pebble", "Silver Gate", "Sunny Bridge", "Golden Porch", "Bright Spoon",
    "Copper Ferry", "Willow Stile", "Heather Bench", "Ember Pot", "Thimble Hill",
    "Quiet Orchard", "Rustic Gate", "Barley Lane", "Pewter Dish", "Hollow Oak",
    "Mellow Harbor", "Juniper Bell", "Honey Path", "Amber Hedge", "Clover Shed",
    "Dapple Pond", "Nimble Fox", "Snug Hearth", "Feather Quilt", "Ribbon Road",
    "Plum Blossom", "Wicker Basket", "Maple Pier", "Linen Parlour", "Sorrel Field",
    "Tidy Garden", "Kindly Lamp", "Fresh Cabbage", "Paper Lantern", "Sage Meadow",
    "Lilac Stairs", "Mossy Kettle", "Rosy Harbor", "Sparrow Path", "Thistle Cove",
    "Wool Carpet", "Gentle Thimble", "Pickled Plum", "Cobbler Lane", "Birch Teapot",
    "Brisk Morning", "Dewy Lawn", "Hazel Bridge", "Quince Jelly", "Tangerine Gate",
    "Violet Shelf", "Spruce Lodge", "Pebble Walk", "Kingfisher Lamp", "Drowsy Orchard",
]


def make_names(count: int, taken: set, rng: random.Random) -> list:
    combos = ["%s %s" % (a, n) for a in ADJECTIVES for n in NOUNS]
    rng.shuffle(combos)
    names = []
    for combo in combos:
        if combo in taken:
            continue
        names.append(combo)
        if len(names) == count:
            return names
    raise SystemExit("not enough generated names")


def build_plan() -> list:
    check_pools()
    rng = random.Random(SEED)
    pools = {
        3: generate(3, 3, rng, base_limit=10 ** 9, tries=3),
        4: generate(4, 2, rng, base_limit=3000, tries=3),
    }
    shipped = []
    for s in SHIPPED:
        rows = tuple(s["words"][r - 1] for r in s["reference"])
        if not is_square(rows) or not unique_placement(s["words"], 3):
            raise SystemExit("shipped board is not a unique square: " + s["name"])
        shipped.append(candidate(3, rows, s["words"], s["name"]))
    # A generated board with the same cards or square as a shipped one is dropped.
    keys = {c["cards_key"] for c in shipped} | {c["sym"] for c in shipped}
    pools[3] = [c for c in pools[3] if c["cards_key"] not in keys and c["sym"] not in keys]
    pools[3] += shipped
    seq = plan(pools)
    taken = {s["name"] for s in SHIPPED}
    names = iter(make_names(COUNT, taken, random.Random(SEED + 1)))
    levels = []
    for board in seq:
        name = board["name"] or next(names)
        levels.append({"name": name, "words": board["words"], "reference": board["reference"],
                       "size": board["size"], "breather": board["breather"],
                       "tags": board["tags"], "score": board["score"]})
    levels = repair_spikes(levels)
    verify(levels)
    if spike_positions([b["score"] for b in levels]):
        raise SystemExit("ramp spikes remain at boards %s" % [z + 1 for z in spike_positions([b["score"] for b in levels])])
    return levels


def spike_positions(scores: list) -> list:
    """0-based boards that are ramp spikes (QA L4): score > max(1.25 * next, next + 1),
    where next is the maximum score of the five boards after it."""
    found = []
    for z in range(len(scores) - 5):
        nxt = max(scores[z + 1:z + 6])
        if scores[z] > max(1.25 * nxt, nxt + 1):
            found.append(z)
    return found


def ordering_ok(levels: list) -> bool:
    """Every plan rule over the final order, plus neighbouring boards sharing at most one card."""
    try:
        verify(levels)
    except SystemExit:
        return False
    return all(len(set(a["words"]) & set(b["words"])) <= 1 for a, b in zip(levels, levels[1:]))


def repair_spikes(levels: list, budget: int = 60) -> list:
    """Swaps a spike board, or one of the five boards after it, with another board of the same
    size (board 1 stays put). verify() re-checks the idea schedule, breathers and band. Name and content move together, so every board keeps
    its name. A swap is kept only when the spike count falls and every plan rule still holds."""
    for _ in range(budget):
        now = spike_positions([b["score"] for b in levels])
        if not now:
            return levels
        best = None
        for z in now:
            # Lower the spike, or raise one of the five boards after it (a harder board there).
            movers = [z] + list(range(z + 1, min(z + 6, len(levels))))
            for a in movers:
                if a == 0:
                    continue
                for j in range(1, len(levels)):
                    if j == a or levels[j]["size"] != levels[a]["size"]:
                        continue
                    cand = list(levels)
                    cand[a], cand[j] = cand[j], cand[a]
                    left = len(spike_positions([b["score"] for b in cand]))
                    if left >= len(now) or (best is not None and left >= best[0]):
                        continue
                    if ordering_ok(cand):
                        best = (left, cand)
        if best is None:
            return levels
        levels = best[1]
    return levels


def verify(levels: list) -> None:
    """Every plan and content rule, checked over the final order. Raises SystemExit."""
    if len(levels) != COUNT:
        raise SystemExit("expected %d boards, got %d" % (COUNT, len(levels)))
    seen = set()
    for p, b in enumerate(levels, start=1):
        size = b["size"]
        rows = tuple(b["words"][r - 1] for r in b["reference"])
        if not is_square(rows):
            raise SystemExit("board %d: reference is not a symmetric square" % p)
        if not unique_placement(b["words"], size):
            raise SystemExit("board %d: not exactly one solution" % p)
        if (3 if p <= THREE_BOARDS else 4) != size:
            raise SystemExit("board %d: wrong size %d" % (p, size))
        if not (size <= len(b["words"]) <= 6):
            raise SystemExit("board %d: card count %d" % (p, len(b["words"])))
        if any(w in BLOCKLIST or w[::-1] in BLOCKLIST for w in b["words"]):
            raise SystemExit("board %d: blocklisted card" % p)
        tags = ideas_of(b["words"], size, list(rows))
        if tags != b["tags"]:
            raise SystemExit("board %d: tag mismatch" % p)
        new = tags - seen
        want = {INTRO_AT[p]} if p in INTRO_AT else set()
        if new != want:
            raise SystemExit("board %d: new ideas %s, schedule says %s" % (p, sorted(new), sorted(want)))
        seen |= tags
    if len(levels[0]["tags"]) > min(len(b["tags"]) for b in levels):
        raise SystemExit("board 1 does not have the fewest ideas")
    intro_boards = [p for p, b in enumerate(levels, start=1) if INTRO_AT.get(p)]
    gaps = [intro_boards[0]] + [b - a for a, b in zip(intro_boards, intro_boards[1:])]
    if max(gaps) > MAX_GAP or intro_boards[-1] < COUNT - MAX_GAP:
        raise SystemExit("idea gaps %s or last idea %d breaks the schedule" % (gaps, intro_boards[-1]))
    for p in sorted(BREATHER_SET):
        b = levels[p - 1]
        before = levels[p - 5:p - 1]
        nxt = levels[p]
        if any(x["size"] != b["size"] for x in before + [nxt]):
            raise SystemExit("breather %d: crosses a size band" % p)
        if not (4 * b["score"] < sum(x["score"] for x in before) and b["score"] < nxt["score"]):
            raise SystemExit("breather %d is not below its four predecessors and next board" % p)
    for k in range(1, COUNT // 9 + 1):
        window = range(9 * k - 1, 9 * k + 2)
        if not any(w in BREATHER_SET for w in window if 1 <= w <= COUNT):
            raise SystemExit("no breather in boards %d-%d" % (window[0], window[-1]))
    counts = Counter(w for b in levels for w in b["words"])
    if max(counts.values()) > REUSE_CAP:
        raise SystemExit("word reused more than %d times" % REUSE_CAP)
    card_keys = [(b["size"], tuple(sorted(b["words"]))) for b in levels]
    if len(set(card_keys)) != COUNT:
        raise SystemExit("two boards share a card set")
    sym_keys = [square_key(tuple(b["words"][r - 1] for r in b["reference"])) for b in levels]
    if len(set(sym_keys)) != COUNT:
        raise SystemExit("two boards are the same square under symmetry")
    seconds = [b["words"][b["reference"][1] - 1] for b in levels if b["size"] == 4]
    if len(set(seconds)) != len(seconds):
        raise SystemExit("two 4x4 boards share a second row")
    names = [b["name"] for b in levels]
    if len(set(names)) != COUNT:
        raise SystemExit("duplicate board names")


def schedule_text(levels: list) -> str:
    rows = []
    for p, b in enumerate(levels, start=1):
        if INTRO_AT.get(p):
            rows.append("%d: %s" % (p, INTRO_AT[p]))
    return ", ".join(rows)


def gd_level(level: dict) -> str:
    return "\t{\"name\":%s,\"words\":[%s],\"reference\":[%s]}" % (
        json.dumps(level["name"]),
        ",".join(json.dumps(w) for w in level["words"]),
        ",".join(str(r) for r in level["reference"]),
    )


FACTORY_TEMPLATE = """extends RefCounted
## Original word-square arrangements: 3x3 levels 1-81 and 4x4 levels 82-190.
## Some levels show spare cards that are not needed. Size is the length of each card.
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
    levels = build_plan()
    print("idea schedule (board: idea): " + schedule_text(levels), file=sys.stderr)
    print("breathers: " + ", ".join("%d (score %d)" % (b, levels[b - 1]["score"]) for b in BREATHERS),
          file=sys.stderr)
    text = render(levels)
    if "--write" in argv:
        FACTORY.write_text(text, encoding="utf-8")
        print("wrote %s" % FACTORY, file=sys.stderr)
    else:
        sys.stdout.write(text)
    print("pools: %d three-letter, %d four-letter words; boards=%d"
          % (len(POOLS[3]), len(POOLS[4]), len(levels)), file=sys.stderr)


FRESH_DEFAULT = 20


def shipped_levels() -> list:
    """The shipped boards, read from the factory file (one JSON entry per line)."""
    levels = []
    for line in FACTORY.read_text(encoding="utf-8").splitlines():
        if line.startswith('\t{"name"'):
            levels.append(json.loads(line.strip().rstrip(",")))
    if len(levels) != COUNT:
        raise SystemExit("expected %d shipped boards in %s, found %d" % (COUNT, FACTORY, len(levels)))
    return levels


def content_problems(levels: list) -> list:
    """Content rules for any set of boards: squares, unique solutions, blocklist,
    card counts, the reuse cap, and no repeated card set, square or 4x4 second row."""
    problems = []
    names = [b["name"] for b in levels]
    if len(set(names)) != len(names):
        problems.append("duplicate board names")
    for w, count in Counter(w for b in levels for w in b["words"]).items():
        if count > REUSE_CAP:
            problems.append("%s is used on %d boards (limit %d)" % (w, count, REUSE_CAP))
    keys, syms, seconds = [], [], []
    for b in levels:
        size = len(b["reference"])
        words = b["words"]
        label = "board %s" % b["name"]
        if size not in (3, 4) or not (size <= len(words) <= 6):
            problems.append(label + ": bad size or card count")
            continue
        rows = tuple(words[r - 1] for r in b["reference"])
        if not is_square(rows):
            problems.append(label + ": reference is not a symmetric square")
        if not unique_placement(words, size):
            problems.append(label + ": not exactly one solution")
        if any(w in BLOCKLIST or w[::-1] in BLOCKLIST for w in words):
            problems.append(label + ": blocklisted card")
        keys.append((size, tuple(sorted(words))))
        syms.append(square_key(rows))
        if size == 4:
            seconds.append(rows[1])
    if len(set(keys)) != len(keys):
        problems.append("two boards share a card set")
    if len(set(syms)) != len(syms):
        problems.append("two boards are the same square under symmetry")
    if len(set(seconds)) != len(seconds):
        problems.append("two 4x4 boards share a second row")
    return problems


def fresh_main(argv: list) -> int:
    import time

    def option(flag: str, default):
        return argv[argv.index(flag) + 1] if flag in argv else default

    seed_text = option("--fresh", None)
    if seed_text is None or not seed_text.lstrip("-").isdigit():
        print("usage: word-square-studio.py --fresh SEED [--count N] [--out PATH]")
        return 2
    seed = int(seed_text)
    count = int(option("--count", FRESH_DEFAULT))
    out_path = option("--out", None)
    if seed == SEED:
        print("seed %d is the shipped seed; pick another" % seed)
        return 2

    started = time.perf_counter()
    shipped = shipped_levels()
    shipped_problems = content_problems(shipped)
    if shipped_problems:
        print("shipped boards do not verify; fix them first")
        for problem in shipped_problems:
            print("PROBLEM: " + problem)
        return 1
    check_pools()
    shipped_keys = {(len(b["reference"]), tuple(sorted(b["words"]))) for b in shipped}
    shipped_syms = {square_key(tuple(b["words"][r - 1] for r in b["reference"])) for b in shipped}
    shipped_seconds = {b["words"][b["reference"][1] - 1] for b in shipped if len(b["reference"]) == 4}
    usage = Counter(w for b in shipped for w in b["words"])

    rng = random.Random(seed)
    pools = {
        3: generate(3, 3, rng, base_limit=10 ** 9, tries=3),
        4: generate(4, 2, rng, base_limit=3000, tries=3),
    }
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    shipped_names = {b["name"] for b in shipped}
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    used_keys, used_syms, seconds = set(shipped_keys), set(shipped_syms), set(shipped_seconds)
    fresh: list = []
    for index in range(count):
        if len(fresh) >= len(name_pool):
            break
        # Alternate 3x3 and 4x4 boards; fresh boards do not follow the shipped idea schedule.
        size = 3 if index % 2 else 4
        options = list(pools[size])
        rng.shuffle(options)
        pick = None
        for c in options:
            if c["cards_key"] in used_keys or c["sym"] in used_syms:
                continue
            if size == 4 and c["second"] in seconds:
                continue
            if any(usage[w] >= REUSE_CAP for w in c["words"]):
                continue
            pick = c
            break
        if pick is None:
            break
        used_keys.add(pick["cards_key"])
        used_syms.add(pick["sym"])
        if size == 4:
            seconds.add(pick["second"])
        usage.update(pick["words"])
        fresh.append({"name": name_pool[len(fresh)], "size": size, "words": pick["words"],
                      "reference": pick["reference"]})

    made = len(fresh)
    problems = content_problems(shipped + fresh) if fresh else []
    duplicates = sum(1 for b in fresh
                     if (len(b["reference"]), tuple(sorted(b["words"]))) in shipped_keys
                     or square_key(tuple(b["words"][r - 1] for r in b["reference"])) in shipped_syms)
    verified = made if not problems and duplicates == 0 else 0
    for problem in problems:
        print("PROBLEM: " + problem)
    if out_path:
        Path(out_path).write_text(json.dumps(fresh, ensure_ascii=False, indent=1), encoding="utf-8")
        print("wrote %d boards to %s" % (made, out_path))
    seconds_taken = time.perf_counter() - started
    print("FRESH word-square-studio seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, made, verified, duplicates, seconds_taken))
    return 0 if made == verified == count else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv[1:]))
    main(sys.argv[1:])
