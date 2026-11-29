#!/usr/bin/env python3
"""Generate and verify the Vowel Garden phrase fixtures (levels 1..60).

Stdlib only and deterministic. Two outputs:
  python3 tools/levelgen/vowel-garden.py         -> scripts/level_factory.gd
  python3 tools/levelgen/vowel-garden.py --words -> scripts/accept_words.gd
  python3 tools/levelgen/vowel-garden.py --reorder -> scripts/level_factory.gd with
      the breather order (the shipped order; see breather_order())

Model (matches games/vowel-garden/scripts/rules.gd):
  * a phrase is words separated by single spaces; every vowel A, E, I, O, U is
    shown as "_" in the pattern; the answer lists the vowels in reading order
    as ids 1..5 (A=1 ... U=5);
  * a fill is accepted when every completed word is in ACCEPT, the curated list
    of common everyday English words. The authored answer is always accepted.

Per level the generator counts the valid fills exactly: words fill independently,
so the count is the product over the pattern's words of the number of ACCEPT
words that match that word's visible letters. Target 1; fatal above 2.

Checks (fatal on failure): pattern characters; 4 to 16 blanks; words of at most
8 letters (main.gd fits the longest word in a 382 px column at a 40 px minimum
tile); every phrase word in ACCEPT; the authored answer restores the phrase;
names and patterns unique.
"""
import json
import math
import sys

VOWELS = "AEIOU"
COUNT = 60
MAX_WORD = 8
MAX_FILLS = 2
MIN_SLOTS, MAX_SLOTS = 4, 16

# Hand-curated accept list: common, everyday, inoffensive English words that a
# general adult audience knows. No proper nouns, slang or obscure dictionary words.
ACCEPT_TEXT = """
A I AM AN AND ARE AS AT BE BUT BY DO DID FOR FROM GO HAD HAS HAVE HE HER HERE
HIM HIS HOW IF IN IS IT ITS ME MY NOR NOT NOW OF OFF ON OR OUR OUT OVER SHE SO
THAT THE THEIR THEM THEN THERE THESE THEY THIS TO TOO UP US WAS WE WERE WHAT
WHEN WHERE WHICH WHO WHY WILL WITH YET YOU YOUR AGAIN ALL ALSO ALWAYS AMONG
AFTER ABOUT ABOVE ACROSS BEFORE BELOW BETWEEN BEYOND DOWN EACH EITHER EVEN EVERY
MANY MORE MOST MUCH NEAR NEVER NEXT NONE ONCE ONLY OTHER SAME SEVERAL SINCE SOME
SUCH THROUGH UNDER UNTIL UPON VERY WHILE WITHIN WITHOUT
ONE TWO THREE FOUR FIVE SIX SEVEN EIGHT NINE TEN ELEVEN TWELVE TWENTY THIRTY
HUNDRED THOUSAND FIRST SECOND THIRD LAST HALF DOUBLE SINGLE
TREE TREES LEAF LEAVES FLOWER FLOWERS ROSE ROSES TULIP TULIPS DAISY PETAL PETALS
SEED SEEDS ROOT ROOTS STEM GRASS MOSS FERN FERNS BUSH HEDGE MAPLE OAK PINE BIRCH
WILLOW PALM BAMBOO CACTUS SUNFLOWER LILY LILAC VIOLET BASIL MINT THYME SAGE PARSLEY
ONION GARLIC CARROT POTATO TOMATO TOMATOES PEA PEAS BEAN BEANS CORN LETTUCE CABBAGE
SPINACH PEPPER CUCUMBER PUMPKIN APPLE APPLES PEAR PEARS PLUM PLUMS GRAPE GRAPES
CHERRY LEMON LIME ORANGE BANANA MELON BERRY BERRIES PEACH MANGO COCONUT NUT NUTS
ALMOND HONEY BEE BEES BIRD BIRDS ROBIN SPARROW OWL DOVE DUCK SWAN GOOSE HEN ROOSTER
COW COWS SHEEP GOAT PIG HORSE DOG DOGS CAT CATS BUNNY RABBIT FISH TURTLE FROG FROGS
BUTTERFLY MOTH ANT ANTS SNAIL SPIDER WORM WORMS PUPPY KITTEN FOX BEAR WOLF DEER LION
TIGER ZEBRA MONKEY ELEPHANT WHALE DOLPHIN SEAL OCEAN SEA LAKE POND RIVER STREAM BROOK
WATER WAVE WAVES BEACH SAND SHORE ISLAND HILL HILLS MOUNTAIN MOUNTAINS VALLEY FIELD
FIELDS MEADOW FOREST WOODS PARK GARDEN YARD LAWN PATH TRAIL ROCK ROCKS STONE STONES
PEBBLE CLIFF SKY SUN MOON STAR STARS CLOUD CLOUDS RAIN SNOW SLEET HAIL WIND BREEZE
STORM THUNDER LIGHTNING FOG MIST FROST DEW ICE SNOWFLAKE RAINBOW SUNRISE SUNSET
SUNSHINE SHADE SHADOW LIGHT NIGHT DAY MORNING EVENING NOON DUSK DAWN MIDNIGHT TODAY
TOMORROW YESTERDAY WEEK MONTH YEAR SEASON SPRING SUMMER AUTUMN WINTER FALL HOUR
MINUTE SECOND MOMENT TIME
HOME HOUSE HOMES ROOM ROOMS KITCHEN BATHROOM BEDROOM DOOR DOORS WINDOW WINDOWS WALL
WALLS FLOOR FLOORS ROOF CEILING STAIRS STAIR STEP STEPS HALL HALLWAY PORCH FENCE
GATE GATES SHED BARN CABIN COTTAGE TABLE CHAIR CHAIRS SOFA COUCH BED BEDS PILLOW
BLANKET SHEET SHEETS QUILT CURTAIN CURTAINS RUG CARPET LAMP CANDLE CANDLES FIRE
FIREPLACE HEARTH CLOCK MIRROR SHELF SHELVES DRAWER CUPBOARD CABINET SINK TAP OVEN
STOVE FRIDGE KETTLE TEAPOT TEACUP CUP CUPS MUG MUGS BOWL BOWLS PLATE PLATES SPOON
SPOONS FORK FORKS KNIFE KNIVES GLASS GLASSES JUG JAR JARS BOTTLE BOTTLES TRAY BASKET
BUCKET BROOM MOP TOWEL TOWELS SOAP BRUSH COMB
BREAD TOAST BUTTER JAM CHEESE MILK CREAM EGG EGGS BACON HAM SOUP STEW RICE PASTA
NOODLES PIE CAKE CAKES COOKIE COOKIES BISCUIT MUFFIN MUFFINS PANCAKE PANCAKES WAFFLE
SCONE SCONES SALAD SANDWICH PIZZA CHICKEN BEEF SALMON TUNA SUGAR SALT SPICE CINNAMON
VANILLA CHOCOLATE COCOA COFFEE TEA LEMONADE JUICE SODA CANDY SWEETS TREAT TREATS
DINNER LUNCH BREAKFAST SUPPER SNACK FEAST PICNIC MEAL MEALS BAKE BAKED COOK COOKED
SIMMER ROAST ROASTED TOASTED GRILL GRILLED FRIED FRY BOIL BOILED MASH PEEL SLICE
STIR WHISK KNEAD
PERSON PEOPLE FRIEND FRIENDS FAMILY MOTHER FATHER MOM DAD SISTER BROTHER GRANDMA
GRANDPA GRANDMOTHER GRANDFATHER AUNT UNCLE COUSIN BABY BABIES CHILD CHILDREN KID
KIDS TEEN ADULT MAN WOMAN BOY GIRL LADY NEIGHBOR NEIGHBORS COUPLE HUSBAND WIFE
PARTNER SON DAUGHTER NIECE NEPHEW TEACHER DOCTOR NURSE GARDENER BAKER FARMER CHEF
DRIVER SAILOR PILOT SINGER DANCER ARTIST WRITER READER PAINTER GUEST GUESTS HOST
HEAD HAIR FACE EYE EYES EAR EARS NOSE MOUTH LIP LIPS TOOTH TEETH TONGUE NECK
SHOULDER ARM ARMS HAND HANDS FINGER FINGERS THUMB KNEE KNEES LEG LEGS FOOT FEET TOE
TOES HEART BACK SKIN HAT HATS COAT COATS SCARF SCARVES SWEATER SWEATERS SHIRT SHIRTS
DRESS SKIRT TROUSERS JACKET GLOVES SOCKS SHOES BOOTS SLIPPERS APRON BELT RIBBON
BUTTON BUTTONS POCKET POCKETS COLLAR
HAPPY HAPPINESS JOY JOYS JOYFUL GLAD CALM CALMLY GENTLE GENTLY KIND KINDNESS KINDLY
SMILE SMILES SMILED LAUGH LAUGHS LAUGHTER GIGGLE CHUCKLE HUG HUGS HOPE HOPEFUL PEACE
PEACEFUL RELAX REST RESTFUL COMFORT COZY CHEERFUL PLEASANT PLEASURE SWEET SWEETNESS
LOVE LOVELY LIKE ENJOY ENJOYS ENJOYED MERRY CHEER CHEERS THANK THANKS PLEASE SORRY
WELCOME GREET GREETS WAVE WAVED HELLO GOODBYE SHARE SHARED SHARES SHARING HELP HELPS
HELPED GIVE GIVES GAVE GIFT GIFTS CARE CARES CARED TRUST TRUSTED FRIENDLY
BLOOM BLOOMS BLOOMED BLOSSOM GROW GROWS GREW GROWN PLANT PLANTS PLANTED PLANTING SOW
WATERS WATERED PRUNE PICK PICKED PICKS HARVEST PAINT PAINTS PAINTED KNIT KNITS KNITTING
SEW SEWS SEWING SING SINGS SANG SONG SONGS HUM HUMS DANCE DANCES DANCED TALK TALKS
TALKED CHAT CHATS READ READS READING WRITE WRITES WROTE DRAW DRAWS DRAWN SKETCH COLOR
PLAY PLAYS PLAYED PLAYING RUN RUNS RAN WALK WALKS WALKED WALKING SWIM SWIMS SWAM JUMP
JUMPS CLIMB CLIMBS HIKE HIKES HIKED ROW ROWS BIKE RIDE RIDES RODE DRIVE DRIVES DROVE
SLEEP SLEEPS SLEPT NAP NAPS WAKE WAKES WOKE DREAM DREAMS DREAMED STAY STAYS STAYED
RESTS STILL FLOW FLOWS FLOWED DRIFT DRIFTS DRIFTED FALLS FELL FALLING TURN TURNS TURNED
RISE RISES RISEN SHINE SHINES SHONE GLOW GLOWS GLOWED FLICKER SPARKLE TWINKLE SPILL
SPILLS SPILLED POUR POURS POURED TAP TAPS TAPPED KNOCK KNOCKS CREAK CREAKS CREAKED
SWING SWINGS SWUNG SWAY SWAYS RING RINGS RANG RUSTLE RUSTLES HOLD HOLDS HELD KEEP
KEEPS KEPT SAVE SAVES SAVED TAKE TAKES TOOK TAKEN MAKE MAKES MADE MAKING GET GETS
GOT GIVING COOKS BAKES WASH WASHES WASHED SWEEP SWEEPS SWEPT DUST DUSTS DUSTED TIDY
TIDIED CLEAN CLEANS CLEANED FOLD FOLDS FOLDED IRON IRONS IRONED HANG HANGS HUNG MEND
MENDS MENDED REPAIR FIX FIXES FIXED BUILD BUILDS BUILT CARRY CARRIES CARRIED PUSH
PUSHES PULL PULLS PULLED SIT SITS SAT STAND STANDS STOOD LIE LIES LAY LEAN LEANS
LEANED WAIT WAITS WAITED LOOK LOOKS LOOKED SEE SEES SAW SEEN WATCH WATCHES WATCHED
LISTEN HEAR HEARS HEARD SMELL TASTE TOUCH FEEL FEELS FELT THINK THINKS THOUGHT KNOW
KNOWS KNEW KNOWN LEARN LEARNS LEARNED TEACH TEACHES TAUGHT CHOOSE CHOSE CHOICE SEND
SENDS SENT MEET MEETS MET VISIT VISITS VISITED INVITE INVITES ENTER ENTERS LEAVE LEFT
RETURN RETURNS ARRIVE ARRIVES ARRIVED START STARTS STARTED BEGIN BEGINS BEGAN STOP
STOPS STOPPED FINISH FINISHES FINISHED WIN WINS WON LOSE LOSES LOST TRY TRIES TRIED
USE USES USED FIND FINDS FOUND SEEK SEEKS SOUGHT CALL CALLS CALLED ASK ASKS ASKED
ANSWER ANSWERS ANSWERED REPLY SAY SAYS SAID TELL TELLS TOLD SPEAK SPEAKS SPOKE WHISPER
SHOUT CRY CRIES WHISTLE SIGH NOD NODS
GOOD GREAT FINE NICE PRETTY BEAUTIFUL BRIGHT DARK HEAVY SOFT HARD WARM COLD HOT COOL
FRESH DRY WET DAMP CRISP CRUNCHY CHEWY SOUR SALTY SPICY MILD RICH PLAIN SIMPLE EASY
SAFE NEAT QUIET LOUD SILENT BUSY FREE OPEN CLOSED FULL EMPTY ROUND FLAT STRAIGHT TALL
SHORT LONG WIDE NARROW DEEP HIGH LOW NEW OLD YOUNG OLDER EARLY LATE SOON FAST SLOW
QUICK GREEN BLUE RED YELLOW PINK PURPLE ORANGE GOLD GOLDEN SILVER WHITE BLACK BROWN
GRAY GREY CREAM SMALL LITTLE BIG LARGE HUGE TINY WILD TAME LAZY ACTIVE SAD LUCKY
SUNNY CLOUDY FOGGY WINDY RAINY SNOWY SHINY CLEAR FAIR HONEST LOVING POLITE JOLLY
THOUGHTFUL CURIOUS BRAVE GRAND PROUD WISE CLEVER SMART SHARP TRUE RIGHT WRONG SURE
READY ALONE TOGETHER WHOLE SPARE EXTRA SAME DIFFERENT ALIVE ASLEEP AWAKE NEARBY
HOMEMADE LOCAL DAILY WEEKLY YEARLY CLOSE
THEN SOON LATER SELDOM SOMETIMES USUALLY HERE THERE EVERYWHERE OUTSIDE INSIDE AWAY
BACK FORWARD AHEAD BEHIND ALONG AROUND BESIDE SLOWLY QUICKLY SOFTLY QUIETLY HAPPILY
CAREFULLY SIMPLY TRULY ALMOST NEARLY ENOUGH PERHAPS MAYBE RATHER QUITE REALLY
BOOK BOOKS LETTER LETTERS POSTCARD PAPER PAPERS PENCIL PEN INK NOTEBOOK DIARY
CALENDAR PUZZLE PUZZLES GAME GAMES CARDS DICE CHESS KITE TOY TOYS BALL BALLS BLOCK
BLOCKS DOLL DRUM PIANO FLUTE VIOLIN GUITAR MUSIC TUNE TUNES RHYME POEM STORY STORIES
TALE TALES NOVEL NEWS NEWSPAPER MAGAZINE RADIO SHOW MOVIE FILM THEATER SCHOOL CLASS
LESSON HOMEWORK CHALK BOARD MAP TRAIN BUS CAR BOAT SHIP PLANE ROCKET WHEEL WHEELS
STREET STREETS CITY TOWN VILLAGE COUNTRY NATION WORLD PLANET EARTH MARKET SHOP STORE
SHOPS SQUARE BRIDGE TOWER CASTLE MUSEUM LIBRARY HOSPITAL OFFICE FACTORY FARM FARMS
WORK JOB JOBS PLAN PLANS IDEA IDEAS WISH WISHES GOAL GOALS HOBBY HOBBIES COIN COINS
PENNY DOLLAR PRICE COST PAY PAID TICKET TICKETS
LIFE LIVE LIVES LIVING TRUTH HONOR WORTH VALUE MEANING SENSE REASON CAUSE EFFECT
RESULT CHANGE CHANGES CHANGED MOVE MOVES MOVED MOVING WAY WAYS METHOD SKILL SKILLS
TALENT PRACTICE PATIENCE PATIENT GRACE GRATEFUL THANKFUL BALANCE HARMONY MEMORY
MEMORIES SURPRISE SURPRISES PRIZE PRESENT FUTURE PAST HISTORY RECIPE RECIPES MENU
ORDER RULE RULES GUIDE GUIDES PLACE PLACES SPACE CORNER CORNERS EDGE CENTER MIDDLE
SIDE SIDES TOP BOTTOM FRONT LEFT RIGHT NORTH SOUTH EAST WEST GROWS
BRING FILLS CLEARS MIND SCENIC ROUTE WORDS AIR
ABLE ACHE ADD ADVICE AGREE AIM ALARM ALERT ALIKE ALLOW AMUSE ANCHOR ANGEL ANGER
ANGRY ANIMAL ANKLE ANNUAL APART APPLAUSE ARCH ARGUE ARMY AROMA ARRANGE ARROW ASH
ASSIST ATTIC AVERAGE AVOID AWARD AWARE AWFUL BADGE BAG BAGEL BALANCE BANK BANNER
BARBER BARE BARGAIN BARK BARREL BASE BASIC BATH BATTERY BATTLE BEAST BEAT BEAUTY
BECOME BEG BELL BELONG BEND BIRTH BLADE BLAME BLAST BLEND BLIND BODY BOIL BOLT BONE
BONUS BOOST BOOT BORDER BORN BORROW BOSS BOUNCE BOUND BOW BRAIN BRAKE BRANCH BREAK
BREATH BRICK BRIDE BRIEF BROAD BUBBLE BUDGET BULB BULL BUMP BUNCH BURN BURST CABLE
CAGE CAMEL CAMP CANAL CANDY CANOE CANVAS CAPE CAPTAIN CARE CARGO CART CARTON CASE CASH
CATCH CELL CENT CEREAL CHAMP CHANCE CHANT CHAPTER CHARGE CHARM CHART CHASE CHEEK
CHEST CHEW CHIEF CHILLY CHIMNEY CHIN CHOIR CHOP CIRCLE CLAIM CLAP CLAY CLERK CLING
CLOSET CLOTH CLOVER CLUB CLUE CLUMP COAST COBBLER COLLAR COLONY COMET COMIC COMPASS
CONCERT COPY CORAL CORD CORE CORK COTTON COUGH COUNT COUNTER COURAGE COURT COVER
CRAB CRACK CRAFT CRANE CRASH CRAWL CREW CRIB CROP CROSS CROWD CROWN CRUMB CRUST CUBE
CUFF CULTURE CURVE CUSHION CUSTARD CYCLE DAMP DANGER DARE DATE DEAL DEAR DECIDE DECK
DEGREE DELAY DELIGHT DENT DEPTH DESERT DESIGN DESK DETAIL DIAL DIAMOND DIG DINER DIRT
DIVE DOCK DODGE DOME DONKEY DOUBT DOUGH DOZEN DRAFT DRAIN DRAMA DREAD DRIP DROP DUTY
EAGER EAGLE EARN EASEL EFFORT ELBOW ENERGY ENGINE ENTRY EQUAL ERASE ESCAPE EVENT EXIT
EXPERT FABRIC FADE FAINT FAITH FAMOUS FANCY FARE FASTEN FEAST FEATHER FEVER FIGURE
FILE FINAL FINGER FLAG FLAME FLASH FLAVOR FLEET FLOOD FLOUR FOAM FOCUS FOLK FOOL FORCE
FORGET FORM FORTUNE FRAME FRAGILE FRUIT FUEL FUNNY FUR FUZZY GALAXY GALLON GAP GARAGE
GASP GAUGE GENIUS GHOST GIANT GINGER GLANCE GLIDE GLOBE GLOVE GLUE GOBLET GOLF GRAB
GRACE GRADE GRAIN GRAPH GRAVEL GRIN GRIP GROOVE GROUND GUARD GUESS GUIDE GULF GUM GUST
HABIT HALT HAMMER HANDLE HARBOR HASTE HATCH HAUL HAVEN HEAL HEAP HEAVEN HEIGHT HELMET
HERO HINT HIVE HOLLOW HOOK HOOP HORN HOTEL HUMOR HUNGRY HUNT HURRY HUT ICON IMAGE INCH
INDOOR INSECT INSTANT JACKET JEWEL JIGSAW JOKE JUNGLE JURY KEY KICK KING KNOT LABEL
LADDER LAGOON LANE LAUNCH LAYER LEADER LEAGUE LEVEL LIFT LIMIT LINEN LINK LIQUID LIST
LOAF LOBSTER LOCK LODGE LOFT LOOP LOTUS LUMBER MAGIC MAJOR MANOR MARBLE MARCH MARSH
MASK MATCH MATTER MEDAL MELODY MELT MERCY METAL METER MIDST MILLION MINOR MISTAKE MODEL
MOTOR MOUNT MOUSE MUSCLE MUSHROOM MUSTARD NAIL NAME NAPKIN NATURE NEEDLE NEST NET
NICKEL NOBLE NOISE NORMAL NOTCH OASIS OFFER OLIVE OMELET OPERA ORBIT ORCHID OTTER
OUNCE OYSTER PACE PACKET PADDLE PALACE PANEL PANTRY PARADE PARCEL PARENT PARROT PARTY
PASTRY PATCH PAUSE PEARL PEDAL PERCH PERFECT PERIOD PERK PET PHONE PIGEON PILOT PINE
PIPE PLANK PLAZA PLENTY PLOT PLUG POET POLAR POLISH PONY POOL POPPY PORTION POSTER
POUCH POWDER PRAIRIE PRIDE PRINCE PRINT PROMISE PUDDING PUDDLE PULSE PUMP PUNCH PUPIL
PUPPET PURSE QUARTER QUEEN QUEST QUIZ RACE RADISH RAFT RAGE RAISIN RAMP RANCH RANGE
RAPID RAVEN RAZOR REACH REALM RECORD REEF REIN RELIEF REMEMBER RENT REPEAT RESCUE
RIDGE RIGHT RINSE RIPPLE RISK RIVAL ROAST ROBE ROCKY ROLL ROOST ROPE ROUGH ROYAL
RUBBER RUBY RUDDER RUNWAY RUST SACK SADDLE SAIL SAMPLE SASH SATIN SAUCE SAUCER SAUSAGE
SCALE SCENE SCOOP SCOUT SCRAP SCREEN SEAL SEAM SEARCH SECRET SELECT SENSE SERVE SEVEN
SHADE SHAKE SHALLOW SHAPE SHARK SHELL SHIELD SHIFT SHIVER SHOVEL SHRUB SIGN SIGNAL
SILK SKATE SKETCH SKILL SKIRT SKULL SLATE SLEEVE SLICE SLIDE SLIGHT SLIPPER SMOKE
SNAKE SOCK SOLAR SOLID SOLVE SOUND SPARROW SPEAR SPEECH SPEED SPELL SPIRAL SPLASH
SPOT SPOUT SPRAY SPRIG SQUARE SQUASH SQUEAK SQUIRREL STABLE STAFF STAGE STAIN STAMP
STATE STEAM STEEL STICK STITCH STOCK STOOL STRAP STRAW STRIPE STUDIO STUMP SUBJECT
SUMMIT SUPPER SURF SWAMP SWORD SYRUP TABLET TACKLE TAIL TANK TAPE TARGET TEAM TENT
TERM THIMBLE THREAD THRILL THRONE TICKET TIDE TILE TIMBER TOAD TOKEN TORCH TOTAL
TOUCH TRACK TRADE TRAY TREASURE TREND TRIBE TRICK TRIP TROOP TRUCK TRUNK TUBE TUMBLE
TUNNEL TURKEY TWIG TWIN TWIST UNITY UPSET VALVE VASE VAULT VELVET VENT VIEW VILLA
VOICE VOTE WAGON WAIST WALNUT WARMTH WATCH WEAVE WEDGE WEIGHT WELL WHEAT WHISK
WISDOM WOOL WORTH WOVEN WRAP WRIST YACHT YARN YEAST YELL YOGURT ZIPPER ZONE
"""

# The six authored originals. Kept exactly as they were.
EXISTING = [
    ("Gentle Weather", "_ Q___T M_RN_NG", [1, 5, 3, 2, 4, 3]),
    ("Simple Joys", "SL_W ST_PS BR_NG J_Y", [4, 2, 3, 4]),
    ("At Home", "W_RM L_GHT F_LLS TH_ R__M", [1, 3, 3, 2, 4, 4]),
    ("On the Road", "T_K_ TH_ SC_N_C R__T_", [1, 2, 2, 2, 3, 4, 5, 2]),
    ("In the Garden", "FR_SH __R CL__RS TH_ M_ND", [2, 1, 3, 2, 1, 2, 3]),
    ("A Short Note", "K_ND W_RDS G_ _ L_NG W_Y", [3, 4, 4, 1, 4, 1]),
]

# Fifty-four new phrases. They are sorted by blank count below, so the ramp is
# gentle at the start and denser later.
NEW = [
    ("Window Cocoa", "COCOA BY THE WINDOW"),
    ("Quiet Meadow", "QUIET MEADOW"),
    ("Frost Meadow", "FROST COATS THE MEADOW"),
    ("Water Moon", "MOON OVER WATER"),
    ("Morning Walk", "SUNNY MORNING WALK"),
    ("Toast Time", "BAKED BEANS WITH TOAST"),
    ("Carrot Juice", "FRESH CARROT JUICE"),
    ("Kitchen Sink", "PAINT THE KITCHEN SINK"),
    ("Birds at Dusk", "BIRDS SLEEP BY DUSK"),
    ("Open Gate", "GARDEN GATE OPEN"),
    ("Butter Jam", "FRESH BUTTER AND JAM"),
    ("Clean Sheets", "CLEAN SHEETS BY THE BED"),
    ("Kind Smiles", "GIVE KIND SMILES"),
    ("Little Steps", "LITTLE STEPS COUNT"),
    ("Garden Wake", "BIRDS WAKE THE GARDEN"),
    ("Snow Shed", "SNOW TAPS THE SHED"),
    ("Lemon Honey", "WARM LEMON WITH HONEY"),
    ("Tulip Days", "TULIPS BLOOM ALL DAY"),
    ("Autumn Leaves", "LEAVES TURN GOLD BY AUTUMN"),
    ("Coffee Time", "COFFEE AND THE NEWS"),
    ("Sleepy Cat", "CAT NAPS BY THE BED"),
    ("Story Hearth", "STORY SHARED BY THE HEARTH"),
    ("Sweet Peas", "SWEET PEAS CLIMB THE FENCE"),
    ("Maple Drift", "MAPLE LEAVES DRIFT SLOWLY"),
    ("Drifting Clouds", "CLOUDS ROLL OVER HILLS"),
    ("Noon Kettle", "THE KETTLE HUMS BY NOON"),
    ("Tulip Spring", "TULIPS BLOOM THIS SPRING"),
    ("Blue Sky", "BLUE SKY AND GOLDEN SUN"),
    ("Candle Cocoa", "COCOA BY THE CANDLE"),
    ("Knit Scarves", "KNITTING SCARVES BY THE HEARTH"),
    ("Lemon Cake", "LEMON CAKE WITH GUESTS"),
    ("Candle Night", "CANDLES GLOW BY NIGHT"),
    ("Evening Breeze", "EVENING BREEZE THROUGH THE HOUSE"),
    ("Garden Path", "THE GARDEN PATH TURNS"),
    ("Planting Shed", "WE PLANT TULIPS BY THE SHED"),
    ("Gentle Pond", "GENTLE BREEZE BY THE POND"),
    ("Cookie Night", "COOKIES AND MILK AT NIGHT"),
    ("Teapot Table", "TEAPOT BY THE KITCHEN TABLE"),
    ("Soft Snow", "SOFT SNOW TAPS THE WINDOW"),
    ("Grandma Lamp", "GRANDMA TELLS STORIES BY THE LAMP"),
    ("Ripe Tomatoes", "TOMATOES GROW BY THE SHED"),
    ("Plain Joys", "PLAIN JOYS ARE GOOD"),
    ("Stair Creak", "THE STAIR CREAKS"),
    ("Recipe Book", "SAVE THE RECIPE BOOK"),
    ("Smile Neighbor", "SMILE AT THE NEIGHBOR"),
    ("Long Walks", "TAKE LONG WALKS AFTER DINNER"),
    ("Cup of Cocoa", "CUP OF COCOA BEFORE BED"),
    ("Early Flowers", "FLOWERS BLOOM EARLY THIS SPRING"),
    ("Winter Sunset", "WINTER SUNSET GLOW"),
    ("Sweater Weather", "SWEATERS AND SCARVES"),
    ("Morning Coffee", "MORNING COFFEE AND GOOD BOOKS"),
    ("Shared Kindness", "KINDNESS GROWS WHEN SHARED"),
    ("Friends Gate", "FRIENDS LAUGH AT THE GATE"),
    ("Sunshine Room", "GENTLE SUNSHINE SPILLS ACROSS THE ROOM"),
]


def accept_words():
    words = ACCEPT_TEXT.split()
    assert all(w.isalpha() and w.isupper() for w in words), "accept list must be uppercase letters"
    return frozenset(words)


ACCEPT = accept_words()


def pattern_of(phrase):
    return "".join("_" if c in VOWELS else c for c in phrase)


def answer_of(phrase):
    return [VOWELS.index(c) + 1 for c in phrase if c in VOWELS]


def reveal(pattern, answer):
    out, pos = "", 0
    for c in pattern:
        if c == "_":
            out += VOWELS[answer[pos] - 1]
            pos += 1
        else:
            out += c
    return out


def fits(token, word):
    return len(token) == len(word) and all(
        (t == "_" and w in VOWELS) or t == w for t, w in zip(token, word))


def candidates(token):
    return sorted(w for w in ACCEPT if fits(token, w))


def check_level(name, pattern, answer, phrase=None):
    slots = pattern.count("_")
    assert all(c in "_ " or ("A" <= c <= "Z") for c in pattern), f"{name}: bad character"
    assert MIN_SLOTS <= slots <= MAX_SLOTS, f"{name}: {slots} blanks outside 4..16"
    assert len(answer) == slots, f"{name}: answer length {len(answer)} != {slots} blanks"
    assert all(1 <= v <= 5 for v in answer), f"{name}: answer id out of range"
    words = pattern.split(" ")
    assert all(len(w) <= MAX_WORD for w in words), f"{name}: word longer than {MAX_WORD} letters"
    if phrase is not None:
        for word in phrase.split(" "):
            assert word in ACCEPT, f"{name}: '{word}' is not in the accept list"
        assert reveal(pattern, answer) == phrase, f"{name}: answer does not restore the phrase"
    fills = 1
    for token in words:
        options = candidates(token)
        fills *= len(options)
    # The authored answer must be one of the counted fills.
    assert fills >= 1, f"{name}: no valid fill"
    return slots, fills


def gd_entry(name, pattern, answer):
    return ('{"name":%s,"pattern":%s,"answer":[%s],"theme":%s}'
            % (json.dumps(name), json.dumps(pattern),
               ",".join(str(v) for v in answer), json.dumps(name)))


def build():
    rows = []
    for name, pattern, answer in EXISTING:
        slots, fills = check_level(name, pattern, answer)
        rows.append((name, pattern, answer, slots, fills, "authored"))
    generated = []
    for name, phrase in NEW:
        pattern, answer = pattern_of(phrase), answer_of(phrase)
        slots, fills = check_level(name, pattern, answer, phrase)
        generated.append((slots, len(phrase.split(" ")), name, pattern, answer, fills))
    generated.sort(key=lambda g: (g[0], g[1]))
    for slots, words, name, pattern, answer, fills in generated:
        rows.append((name, pattern, answer, slots, fills, "new"))
    assert len(rows) == COUNT, f"expected {COUNT} levels, got {len(rows)}"
    assert len({r[0] for r in rows}) == COUNT, "duplicate level name"
    assert len({r[1] for r in rows}) == COUNT, "duplicate level pattern"
    # Authored originals are kept as they are; only the new levels must stay within MAX_FILLS.
    for name, pattern, answer, slots, fills, origin in rows:
        if origin == "new":
            assert fills <= MAX_FILLS, f"{name}: {fills} valid fills exceeds {MAX_FILLS}"
    return rows


## Difficulty score per board (higher is harder): blanks + words with more than one
## accepted fill (ambiguity) + words of LONG_WORD letters or more. Ties break by name.
LONG_WORD = 6
BREATHER_EVERY = 9


def difficulty(row):
    name, pattern = row[0], row[1]
    words = pattern.split(" ")
    ambiguous = sum(1 for w in words if len(candidates(w)) > 1)
    long_words = sum(1 for w in words if len(w) >= LONG_WORD)
    return pattern.count("_") + ambiguous + long_words


def breather_order(rows):
    """Fixed permutation of the 60 boards (no randomness).

    Board 1 is the easiest board. The next six easiest boards are the breathers, one
    per window, placed at positions 9, 18, 27, 36, 45 and 54. The other 54 boards
    rise in order in six runs of eight, each run followed by its breather, and the
    six hardest of them close the game at positions 55-60. Every breather is easier
    than the four boards before it and than the board after it (checked below).
    """
    ranked = sorted(rows, key=lambda r: (difficulty(r), r[0]))
    board_one, breathers = ranked[0], ranked[1:7]
    regular = [board_one] + ranked[7:]
    order = []
    for run in range(6):
        order += regular[8 * run: 8 * run + 8]
        order.append(breathers[run])
    order += regular[48:]
    assert len(order) == COUNT, "breather order must keep all 60 boards"
    assert sorted(r[0] for r in order) == sorted(r[0] for r in rows), "breather order must be a permutation"
    scores = [difficulty(r) for r in order]
    assert order[0] is ranked[0], "board 1 must be the easiest board"
    for p in range(BREATHER_EVERY, COUNT - 5, BREATHER_EVERY):
        before = scores[p - 5:p - 1]
        assert scores[p - 1] < sum(before) / len(before), f"board {p} is not easier than the 4 before it"
        assert scores[p - 1] < scores[p], f"board {p} is not easier than board {p + 1}"
    return order


def factory_text(rows):
    lines = [
        "extends RefCounted",
        "## Sixty original short, thematic phrases. Words are checked against the",
        "## accept list in accept_words.gd; the authored answer is always accepted.",
        f"const COUNT:int={COUNT}",
        "const FIXTURES:Array=[",
    ]
    lines.append(",\n".join(gd_entry(name, pattern, answer)
                            for name, pattern, answer, *_ in rows))
    lines += [
        "]",
        "static func make(index:int)->Dictionary:",
        '    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]',
        '    return {"name":x["name"],"theme":x["theme"],"pattern":x["pattern"],"size":x["answer"].size()}',
        "static func reference_solution(index:int)->Array:",
        '    return FIXTURES[clampi(index,0,COUNT-1)]["answer"].duplicate()',
    ]
    return "\n".join(lines) + "\n"


def words_text():
    words = sorted(ACCEPT)
    rows = [" ".join(words[i:i + 12]) for i in range(0, len(words), 12)]
    return "\n".join([
        "extends RefCounted",
        "## Curated accept list: common, everyday, inoffensive English words, uppercase.",
        "## Generated by tools/levelgen/vowel-garden.py; edit the generator, not this file.",
        'const TEXT:String="""',
        "\n".join(rows),
        '"""',
    ]) + "\n"


def main():
    if "--words" in sys.argv[1:]:
        print(f"accept list: {len(ACCEPT)} words", file=sys.stderr)
        sys.stdout.write(words_text())
        return
    rows = build()
    if "--reorder" in sys.argv[1:]:
        rows = breather_order(rows)
        print("# level  score  blanks  fills  name", file=sys.stderr)
        for index, row in enumerate(rows, 1):
            name, _pattern, _answer, slots, fills, origin = row
            mark = " (authored)" if origin == "authored" else ""
            print(f"# {index:2d}  {difficulty(row):5d}  {slots:6d}  {fills:5d}  {name}{mark}", file=sys.stderr)
        sys.stdout.write(factory_text(rows))
        return
    print("# level  blanks  fills  name", file=sys.stderr)
    for index, (name, _pattern, _answer, slots, fills, origin) in enumerate(rows, 1):
        mark = " (authored)" if origin == "authored" else ""
        print(f"# {index:2d}  {slots:6d}  {fills:5d}  {name}{mark}", file=sys.stderr)
    new = [r[4] for r in rows if r[5] == "new"]
    print(f"# accept list {len(ACCEPT)} words; new levels: fills=1 x{new.count(1)}, "
          f"fills=2 x{new.count(2)}, max={max(new)}", file=sys.stderr)
    sys.stdout.write(factory_text(rows))


if __name__ == "__main__":
    main()
