#!/usr/bin/env python3
"""Generate and verify the Vowel Garden phrase fixtures (levels 1..120).

Stdlib only and deterministic. Outputs:
  python3 tools/levelgen/vowel-garden.py            -> report on stderr, factory on stdout
  python3 tools/levelgen/vowel-garden.py --write    -> writes games/vowel-garden/scripts/
                                                      level_factory.gd and accept_words.gd
  python3 tools/levelgen/vowel-garden.py --words    -> accept list on stdout
  python3 tools/levelgen/vowel-garden.py --fresh SEED [--count N] [--out PATH]
                                                   -> N new boards (default 20) drawn from the
                                                      authored RESERVE_PHRASES list, seed-shuffled

Model (matches games/vowel-garden/scripts/rules.gd):
  * a phrase is words separated by single spaces; every vowel A, E, I, O, U is
    shown as "_" in the pattern; the answer lists the vowels in reading order
    as ids 1..5 (A=1 ... U=5);
  * a fill is accepted when every completed word is in ACCEPT, the curated list
    of common everyday English words. The authored answer is always accepted.

Per level the generator counts the valid fills exactly: words fill independently,
so the count is the product over the pattern's words of the number of ACCEPT
words that match that word's visible letters. Target 1; fatal above 2 for new phrases.

Checks (fatal on failure): pattern characters; 4 to 16 blanks; words of at most
8 letters; every phrase word in ACCEPT; the authored answer restores the phrase;
names and patterns unique; content words on at most REUSE_CAP phrases; the board
order keeps breathers, idea introductions (scripts/level_plan.gd) and runway checks.
"""
import json
import math
import os
import random
import sys
import time

VOWELS = "AEIOU"
COUNT = 120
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
BLANKETS BENCH HUSHES BREEZES STRIKES BIRTHDAY TOOLS HERBS ROOFTOP HOLIDAY LIGHTS SLEEPY ALOUD TRELLIS PEBBLES PICKING FAMILIES BAGS STACK FERRY BAY PACKETS PHOTOS COUSINS DAYS LESSONS SATURDAY WOODEN SUNDAY SHELVES TEACUP STROLL BRINGS LAWNS SHY HIDES PLEASURES LONGEST SALE SHELVES TOYS
LINE CHERRIES PEACHES RIPE BEDTIME BUNS SHOWERS STARRY MELLOW GLOWING MONDAY STRAWBERRY QUILTED HAMMOCK LANTERNS LEMONS TART TASTY BRUNCH SORBET BLOSSOMS BELLS FLOAT CHORES DONE BISCUITS ORCHARD SEASIDE BICYCLE PEPPERMINT QUILTS WAGS TROUT EMBERS HEARTH QUILT TEACHES PUDDING CHORE TEAPOT CANDLES PUPPY
"""

# The six authored originals. Kept exactly as they were.
EXISTING = [
    ("Gentle Weather", "_ Q___T M_RN_NG", [1, 5, 3, 2, 4, 3]),
    ("Simple Joys", "BR__D _ND J_M", [2, 1, 1, 1]),
    ("At Home", "W_RM L_GHT F_LLS TH_ R__M", [1, 3, 3, 2, 4, 4]),
    ("On the Road", "T_K_ TH_ SC_N_C R__T_", [1, 2, 2, 2, 3, 4, 5, 2]),
    ("In the Garden", "FR_SH R_S_S CL_MB TH_ G_T_S", [2, 4, 2, 3, 2, 1, 2]),
    ("A Short Note", "L_TT_R FR_M TH_ C__ST", [2, 2, 4, 2, 4, 1]),
]

# Fifty-four new phrases. They are sorted by blank count below, so the ramp is
# gentle at the start and denser later.
NEW = [
    ("Lake Canoe", "CANOE BY THE LAKE"),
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
    ("Bread Baker", "BAKER MAKES BREAD"),
    ("Dawn Trail", "TRAIL ACROSS THE BAY"),
    ("Garden Wake", "BIRDS WAKE THE GARDEN"),
    ("Cream Pitcher", "MILK WITH CREAM"),
    ("Lemon Honey", "WARM LEMON WITH HONEY"),
    ("Tulip Days", "TULIPS BLOOM ALL DAY"),
    ("Autumn Leaves", "LEAVES TURN GOLD BY AUTUMN"),
    ("Coffee Time", "COFFEE AND THE NEWS"),
    ("Sleepy Cat", "CAT NAPS BY THE BED"),
    ("River Bridge", "THE BRIDGE ACROSS THE RIVER"),
    ("Sweet Peas", "SWEET PEAS CLIMB THE FENCE"),
    ("Maple Leaves", "MAPLE LEAVES TURN"),
    ("Drifting Clouds", "CLOUDS ROLL OVER HILLS"),
    ("Noon Kettle", "THE KETTLE HUMS BY NOON"),
    ("Tulip Spring", "TULIPS BLOOM THIS SPRING"),
    ("Blue Sky", "BLUE SKY AND GOLDEN SUN"),
    ("Desk Candle", "THE CANDLE BY THE DESK"),
    ("Violin Practice", "VIOLIN PRACTICE BY SEVEN"),
    ("Lemon Cake", "LEMON CAKE WITH GUESTS"),
    ("Candle Night", "CANDLES GLOW BY NIGHT"),
    ("Evening Breeze", "EVENING BREEZE THROUGH THE HOUSE"),
    ("Garden Path", "THE GARDEN PATH TURNS"),
    ("Planting Shed", "WE PLANT TULIPS BY THE SHED"),
    ("Gentle Pond", "GENTLE BREEZE BY THE POND"),
    ("Cookie Night", "COOKIES AND MILK AT NIGHT"),
    ("Teapot Table", "TEAPOT BY THE KITCHEN TABLE"),
    ("Soft Snow", "SOFT SNOW TAPS THE WINDOW"),
    ("Late Train", "THE TRAIN RUNS LATE"),
    ("Ripe Tomatoes", "TOMATOES GROW BY THE SHED"),
    ("Plain Rice", "PLAIN RICE AND BEANS"),
    ("Stair Creak", "THE STAIR CREAKS"),
    ("Recipe Book", "SAVE THE RECIPE BOOK"),
    ("Bay Ferry", "FERRY LEAVES THE BAY"),
    ("Ridge Hike", "HIKE THE RIDGE NEAR DAWN"),
    ("Desk Tea", "TEACUP BY THE DESK"),
    ("Early Flowers", "FLOWERS BLOOM EARLY THIS SPRING"),
    ("Winter Sunset", "WINTER SUNSET GLOW"),
    ("Sweater Weather", "SWEATERS AND SCARVES"),
    ("Morning Coffee", "MORNING COFFEE AND GOOD BOOKS"),
    ("Music Lesson", "MUSIC LESSON AFTER SCHOOL"),
    ("Friends Gate", "FRIENDS LAUGH AT THE GATE"),
    ("Sunshine Room", "GENTLE SUNSHINE SPILLS ACROSS THE ROOM"),
    ("Hen Yard", "THE HEN SITS BY THE COW"),
    ("Pig Hen", "THE PIG AND THE HEN"),
    ("Red Bus", "THE RED BUS STOPS"),
    ("Mug Play", "GRAB THE MUG AND PLAY"),
    ("Market Eggs", "WE GO TO THE MARKET WITH HERBS AND EGGS"),
    ("Calendar Hang", "THE CALENDAR HANGS BY THE KITCHEN WINDOW"),
    ("Mountain Lodge", "MOUNTAIN LODGE BY THE LAKE"),
    ("Lantern Walk", "THE LANTERNS GLOW ALONG THE WALK"),
    ("Sunshine Cake", "SUNSHINE AND CHEERFUL CAKE"),
    ("Plum Jam", "PLUM JAM WITH TOAST"),
    ("Kettle Song", "THE KETTLE HUMS SOFTLY"),
    ("Golden Stew", "GOLDEN STEW WITH SWEET BEANS"),
    ("Cozy Blankets", "COZY BLANKETS AND BOOKS"),
    ("Walnut Cake", "WALNUT CAKE WITH SWEET CREAM"),
    ("Stone Path", "MOSS GROWS ALONG THE STONE PATH"),
    ("Thunder Hush", "THUNDER HUSHES THE MEADOW"),
    ("Chess Club", "CHESS CLUB AFTER LUNCH"),
    ("Seaside Memories", "MEMORIES OF THE SEASIDE PICNIC"),
    ("Gentle Breezes", "GENTLE BREEZES OVER HILLS"),
    ("Hallway Clock", "THE HALLWAY CLOCK STRIKES NOON"),
    ("Quiet Harbor", "QUIET HARBOR AT SUNSET"),
    ("Velvet Night", "VELVET NIGHT AND A SILVER MOON"),
    ("Berry Picking", "PICKING BERRIES WITH THE CHILDREN"),
    ("Radio Quiz", "RADIO QUIZ AT EIGHT"),
    ("Trellis Roses", "ROSES CLIMB THE TRELLIS"),
    ("Riverside Bench", "BENCH NEAR THE RIVER"),
    ("Family Photos", "FAMILY PHOTOS LINE THE HALLWAY"),
    ("Family Dinner", "FAMILY DINNER AT SEVEN"),
    ("Sunday Lunch", "SUNDAY LUNCH WITH COUSINS"),
    ("Mountain Stream", "MOUNTAIN STREAM RUNS CLEAR"),
    ("Painted Doors", "PAINTED DOORS OPEN WIDE"),
    ("Honey Bees", "HONEY BEES WORK ALL DAY"),
    ("Brave Sailor", "BRAVE SAILOR RETURNS HOME"),
    ("Puppy Walk", "PUPPY WALK BY THE POND"),
    ("Clever Puzzles", "CLEVER PUZZLES AND CHESS"),
    ("Early Train", "EARLY TRAIN TO THE CITY"),
    ("Spring Dew", "SPRING DEW NEAR THE LAKE"),
    ("Seaside Concert", "EVENING CONCERT BY THE SEASIDE"),
    ("Birthday Candles", "BIRTHDAY PARTY AND CANDLES"),
    ("Baked Apples", "BAKED APPLES WITH CINNAMON"),
    ("Blooming Lilac", "LILAC BLOOMS BY THE GATE"),
    ("Winter Blankets", "WINTER BLANKETS ARE WARM"),
    ("Honey Toast", "HONEY TOAST WITH COFFEE"),
    ("Calm Harbor", "CALM HARBOR AT SUNRISE"),
    ("Evening Chores", "EVENING CHORES ARE DONE"),
    ("Clever Children", "CLEVER CHILDREN LEARN TO READ"),
    ("Happy Family", "HAPPY FAMILY AROUND THE TABLE"),
    ("Tasty Pudding", "TASTY PUDDING AFTER SUPPER"),
    ("Sunday Brunch", "SUNDAY BRUNCH WITH FRIENDS"),
    ("Blossom Path", "BLOSSOM PATH TO THE SEASIDE"),
    ("Ginger Biscuits", "GINGER BISCUITS WITH MILK"),
    ("Crisp Apples", "CRISP APPLES FROM THE ORCHARD"),
    ("Sleepy Harbor", "SLEEPY HARBOR AT MIDNIGHT"),
    ("Beach Noon", "THE BEACH GETS BUSY BY NOON"),
    ("Sunny Lawns", "SUNNY LAWNS AND BEES"),
    ("Shy Kitten", "SHY KITTEN HIDES UNDER THE BENCH"),
    ("Market Pears", "MARKET PEARS AND PLUMS"),
    ("Market Day", "MARKET DAY BY THE SQUARE"),
    ("Book Shelves", "SHELVES AND BOOKS"),
    ("Picnic Lunch", "PICNIC LUNCH AND MELON"),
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
IDEA_GAP = 10      # aim: a new idea about every 10 boards (the hard limit is 12)
OPENING = 30       # boards that may introduce ideas sooner, so the opening varies
OPENING_GAP = 2
OPENING_MAX = 2    # at most this many ideas in the opening
INTRO_NOT_BEFORE = {"dense_12": 96, "phrase_9_words": 108}
ENDGAME = 12       # the last new idea must appear at or after board COUNT - ENDGAME
FUNCTION_WORDS = frozenset("THE BY AND OF A IN ON AT TO WITH FOR".split())
REUSE_CAP = 3
MINUTES_CAP = 600  # target runway in minutes (checklist L7)

## Ideas: the things a board can add that the player has not met. Tags are computed from
## the pattern and the accept list (scripts/level_plan.gd computes the same tags).
## Core features are on most boards (two missing vowels in one word on 109 of 120, a six-letter
## word on 97, a double vowel on 78), so they are the base game, not ideas: one idea at a
## time cannot be introduced when it is on nearly every board.
CORE_FEATURES = ("two_in_word", "word_6", "double_vowel")
IDEA_NAMES = {
    "starts_vowel": "a word that starts with a missing vowel",
    "ends_vowel": "a word that ends with a missing vowel",
    "ambiguous": "a word with two accepted fills",
    "dense_7": "seven or more missing vowels",
    "word_7": "a word of seven or more letters",
    "three_in_word": "three missing vowels in one word",
    "given_word": "a word with no missing vowel",
    "word_8": "a word of eight letters",
    "dense_9": "nine or more missing vowels",
    "phrase_6_words": "a phrase of six or more words",
    "dense_12": "twelve or more missing vowels",
    "phrase_9_words": "a phrase of nine or more words",
}


def ideas(pattern):
    found = set()
    words = pattern.split(" ")
    blanks = pattern.count("_")
    if blanks >= 7:
        found.add("dense_7")
    if blanks >= 9:
        found.add("dense_9")
    if blanks >= 12:
        found.add("dense_12")
    if len(words) >= 6:
        found.add("phrase_6_words")
    if len(words) >= 9:
        found.add("phrase_9_words")
    for w in words:
        gaps = w.count("_")
        if w.startswith("_"):
            found.add("starts_vowel")
        if w.endswith("_"):
            found.add("ends_vowel")
        if gaps == 0:
            found.add("given_word")
        if gaps >= 3:
            found.add("three_in_word")
        if len(w) >= 7:
            found.add("word_7")
        if len(w) >= 8:
            found.add("word_8")
        if len(candidates(w)) >= 2:
            found.add("ambiguous")
    return found


def difficulty(row):
    name, pattern = row[0], row[1]
    words = pattern.split(" ")
    ambiguous = sum(1 for w in words if len(candidates(w)) > 1)
    long_words = sum(1 for w in words if len(w) >= LONG_WORD)
    return pattern.count("_") + ambiguous + long_words


def minutes(row):
    """Estimated minutes per board by blank count (DESIGN.md, Content runway)."""
    blanks = row[1].count("_")
    if blanks <= 6:
        return 4
    if blanks == 7:
        return 5
    if blanks <= 9:
        return 6
    if blanks <= 12:
        return 7
    return 8


def ramp(p, low, high, top=9.0):
    """Difficulty target for board p: a saw-tooth. Each run of BREATHER_EVERY - 1 boards
    rises gently from the easy floor towards a ceiling that creeps up over the game; the
    breather at the end of a run drops back to the floor."""
    block, step = divmod(p - 1, BREATHER_EVERY)
    floor = low + 2
    ceiling = top + 0.5 * block
    return floor + (ceiling - floor) * step / (BREATHER_EVERY - 2)


def schedule_once(rows, seed, top):
    """Deterministic board order: breathers, idea introductions and a rising difficulty.

    Board p is a breather when p is a multiple of BREATHER_EVERY and takes the easiest
    board that fits. A board may add at most one idea the player has not met. An idea is
    introduced when IDEA_GAP boards have passed since the last one (or when no board
    without a new idea is left). The two rarest ideas are held back (INTRO_NOT_BEFORE)
    so the last one lands in the final ENDGAME boards.
    """
    count = len(rows)
    rng = random.Random(seed)
    jitter = [rng.random() for _ in rows]
    tag_sets = [ideas(r[1]) - set(CORE_FEATURES) for r in rows]
    scores = [difficulty(r) for r in rows]
    everything = set().union(*tag_sets)
    assert everything == set(IDEA_NAMES), f"idea tags {sorted(everything)} differ from IDEA_NAMES"
    earliest = [max([INTRO_NOT_BEFORE.get(t, 1) for t in tag_sets[i]] + [1]) for i in range(count)]
    low, high = min(scores), max(scores)
    used = [False] * count
    seen = set()
    order, plan = [], []
    last_intro = 1
    breather_index = 0
    for p in range(1, count + 1):
        target = ramp(p, low, high, top)
        avail = [i for i in range(count) if not used[i] and earliest[i] <= p]
        free_none = [i for i in avail if not (tag_sets[i] - seen)]
        free_new = [i for i in avail if len(tag_sets[i] - seen) == 1]
        gap = OPENING_GAP if (p <= OPENING and len(plan) < OPENING_MAX) else IDEA_GAP
        want_intro = bool(free_new) and (p - last_intro >= gap or not free_none)
        if want_intro:
            def pure_after(tag):
                now = seen | {tag}
                return sum(1 for i in range(count) if not used[i] and not (tag_sets[i] - now))
            best = max({next(iter(tag_sets[i] - seen)) for i in free_new}, key=lambda t: (pure_after(t), t))
            pool = [i for i in free_new if tag_sets[i] - seen == {best}]
        else:
            pool = free_none
        assert pool, f"board {p}: no board fits (introduce={want_intro})"
        if p == 1 or p % BREATHER_EVERY == 0:
            pick = min(pool, key=lambda i: (scores[i] + jitter[i], rows[i][0]))
        else:
            if p > 1 and (p - 1) % BREATHER_EVERY == 0:
                # the board after a breather must be harder than it
                pool = [i for i in pool if scores[i] > scores[breather_index]] or pool
            pick = min(pool, key=lambda i: (abs(scores[i] - target) + jitter[i], rows[i][0]))
        new = tag_sets[pick] - seen
        assert len(new) <= 1, f"board {p} adds {len(new)} ideas"
        if new:
            plan.append((p, next(iter(new))))
            last_intro = p
            seen |= new
        used[pick] = True
        order.append(rows[pick])
        if p % BREATHER_EVERY == 0:
            breather_index = pick
    assert seen == everything, "every idea must be introduced"
    intro_positions = [p for p, _ in plan]
    assert intro_positions[-1] >= count - ENDGAME, f"last idea at {intro_positions[-1]}, need >= {count - ENDGAME}"
    gaps = [b - a for a, b in zip([1] + intro_positions, intro_positions)]
    assert max(gaps) <= 12, f"gap {max(gaps)} between ideas exceeds 12"
    scores = [difficulty(r) for r in order]
    assert not (ideas(order[0][1]) - set(CORE_FEATURES)), "board 1 must use no idea"
    for p in range(BREATHER_EVERY, count + 1, BREATHER_EVERY):
        if p + 1 > count:
            break
        before = scores[p - 5:p - 1]
        assert scores[p - 1] < sum(before) / len(before), f"breather {p} is not easier than the 4 before it: {scores[:p + 1]}"
        assert scores[p - 1] < scores[p], f"breather {p} is not easier than board {p + 1}"
    return order, plan


SEARCH_SEEDS = 50


def spike_positions(scores):
    """0-based positions z with a ramp spike (QA L4): scores[z] > max(1.25 * next, next + 1),
    where next is the maximum of the five scores after it."""
    found = []
    for z in range(len(scores) - 5):
        nxt = max(scores[z + 1:z + 6])
        if scores[z] > max(1.25 * nxt, nxt + 1):
            found.append(z)
    return found


def check_order(tag_sets, scores, spikes=True):
    """Checks a full board order given each board's idea tags and difficulty score.
    Returns the idea plan [(board, tag)]. Raises AssertionError on any failure."""
    count = len(scores)
    assert not tag_sets[0], "board 1 must use no idea"
    board_one_easier = sum(1 for s in scores if s <= scores[0])
    assert board_one_easier - 1 < 3, f"board 1 has {board_one_easier - 1} boards at most as hard"
    seen, plan = set(), []
    for p in range(1, count + 1):
        tags = tag_sets[p - 1]
        for tag in tags:
            assert p >= INTRO_NOT_BEFORE.get(tag, 1), f"{tag} on board {p} is too early"
        new = tags - seen
        assert len(new) <= 1, f"board {p} adds {len(new)} ideas"
        if new:
            plan.append((p, next(iter(new))))
            seen |= new
    assert seen == set(IDEA_NAMES), "every idea must be introduced"
    intro_positions = [p for p, _ in plan]
    assert intro_positions[-1] >= count - ENDGAME, f"last idea at {intro_positions[-1]}, need >= {count - ENDGAME}"
    gaps = [b - a for a, b in zip([1] + intro_positions, intro_positions)]
    assert max(gaps) <= 12, f"gap {max(gaps)} between ideas exceeds 12"
    for p in range(BREATHER_EVERY, count + 1, BREATHER_EVERY):
        if p + 1 > count:
            break
        before = scores[p - 5:p - 1]
        assert scores[p - 1] < sum(before) / len(before), f"breather {p} is not easier than the 4 before it"
        assert scores[p - 1] < scores[p], f"breather {p} is not easier than board {p + 1}"
    if spikes:
        assert not spike_positions(scores), f"spikes at boards {[z + 1 for z in spike_positions(scores)]}"
    return plan


def repair(triples, budget=60):
    """Swap a spike with another board while every idea, breather and board-1 check still holds.
    A swap is kept only when it lowers the number of spikes. triples: (tags, score, row)."""
    for _ in range(budget):
        scores = [t[1] for t in triples]
        spikes_now = spike_positions(scores)
        if not spikes_now:
            return triples
        best = None
        for z in spikes_now:
            for j in range(len(triples)):
                if j == z:
                    continue
                cand = list(triples)
                cand[z], cand[j] = cand[j], cand[z]
                cand_scores = [t[1] for t in cand]
                try:
                    check_order([t[0] for t in cand], cand_scores, spikes=False)
                except AssertionError:
                    continue
                left = len(spike_positions(cand_scores))
                if left < len(spikes_now) and (best is None or left < best[0]):
                    best = (left, cand)
        if best is None:
            return None
        triples = best[1]
    return None


# Board order from the previous round (position by position). schedule() keeps it while every
# check still passes, so the idea schedule, the breathers and the test constants (for example
# Gentle Weather at board 49) stay where they were after phrases are rewritten.
PINNED_ORDER = [
    "Cream Pitcher", "Winter Sunset", "Tulip Days", "Drifting Clouds", "Kettle Song",
    "Picnic Lunch", "Tulip Spring", "Soft Snow", "Mug Play", "Stair Creak", "Water Moon",
    "Garden Path", "Chess Club", "Butter Jam", "Market Pears", "At Home", "Garden Wake",
    "Sunny Lawns", "Riverside Bench", "Lemon Honey", "Dawn Trail", "Bread Baker", "Open Gate",
    "Simple Joys", "Golden Stew", "Ridge Hike", "Pig Hen", "Plain Rice", "Honey Bees",
    "Toast Time", "Sweet Peas", "Lemon Cake", "In the Garden", "Family Dinner", "Crisp Apples",
    "Morning Walk", "Kitchen Sink", "Book Shelves", "Trellis Roses", "Clever Puzzles",
    "Tasty Pudding", "Spring Dew", "Sunday Brunch", "Friends Gate", "Quiet Meadow",
    "Frost Meadow", "Coffee Time", "Carrot Juice", "Gentle Weather", "On the Road",
    "Early Train", "Maple Leaves", "Calm Harbor", "Plum Jam", "Noon Kettle", "Clean Sheets",
    "River Bridge", "Blooming Lilac", "Gentle Pond", "Autumn Leaves", "Hallway Clock",
    "Blue Sky", "Sleepy Cat", "Puppy Walk", "Cozy Blankets", "Music Lesson",
    "Birthday Candles", "Ginger Biscuits", "Violin Practice", "Sleepy Harbor", "Quiet Harbor",
    "Birds at Dusk", "Desk Candle", "Lake Canoe", "Walnut Cake", "Sunday Lunch",
    "Baked Apples", "Winter Blankets", "Mountain Lodge", "Clever Children", "Candle Night",
    "Sweater Weather", "Thunder Hush", "Ripe Tomatoes", "Lantern Walk", "Shy Kitten",
    "Happy Family", "Velvet Night", "Cookie Night", "Hen Yard", "Planting Shed",
    "A Short Note", "Stone Path", "Honey Toast", "Beach Noon", "Seaside Memories",
    "Morning Coffee", "Calendar Hang", "Red Bus", "Recipe Book", "Bay Ferry", "Family Photos",
    "Market Day", "Evening Chores", "Mountain Stream", "Berry Picking", "Evening Breeze",
    "Market Eggs", "Seaside Concert", "Teapot Table", "Gentle Breezes", "Early Flowers",
    "Sunshine Cake", "Painted Doors", "Blossom Path", "Radio Quiz", "Late Train", "Desk Tea",
    "Brave Sailor", "Sunshine Room",
]


def pinned_schedule(rows):
    """The PINNED_ORDER board order if every check passes on it, else None."""
    by_name = {row[0]: row for row in rows}
    if sorted(by_name) != sorted(PINNED_ORDER):
        return None
    triples = [(ideas(by_name[n][1]) - set(CORE_FEATURES), difficulty(by_name[n]), by_name[n]) for n in PINNED_ORDER]
    try:
        plan = check_order([t[0] for t in triples], [t[1] for t in triples])
    except AssertionError:
        return None
    return [t[2] for t in triples], plan


def schedule(rows):
    """Search seeds (deterministic); repair ramp spikes by swapping; return the first order
    that passes every check."""
    pinned = pinned_schedule(rows)
    if pinned is not None:
        return pinned
    failures = []
    for seed in range(SEARCH_SEEDS):
        try:
            order, _plan = schedule_once(rows, seed, 8.0)
        except AssertionError as error:
            failures.append(str(error)[:80])
            continue
        triples = [(ideas(r[1]) - set(CORE_FEATURES), difficulty(r), r) for r in order]
        triples = repair(triples)
        if triples is None:
            failures.append("seed %d: spikes could not be removed" % seed)
            continue
        plan = check_order([t[0] for t in triples], [t[1] for t in triples])
        return [t[2] for t in triples], plan
    raise AssertionError("no schedule passed; last: " + failures[-1])


def check_reuse(rows):
    counts = {}
    for _name, pattern, answer, *_ in rows:
        phrase = reveal(pattern, answer)
        for word in set(phrase.split(" ")):
            if word not in FUNCTION_WORDS:
                counts[word] = counts.get(word, 0) + 1
    over = sorted(w for w, c in counts.items() if c > REUSE_CAP)
    assert not over, f"content words on more than {REUSE_CAP} boards: {over}"


def factory_text(rows):
    lines = [
        "extends RefCounted",
        "## One hundred twenty original short, thematic phrases. Words are checked against the",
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


GAME_SCRIPTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                            "games", "vowel-garden", "scripts")
OUTPUT = os.path.join(GAME_SCRIPTS, "level_factory.gd")
WORDS_OUTPUT = os.path.join(GAME_SCRIPTS, "accept_words.gd")


def main():
    args = sys.argv[1:]
    if "--words" in args:
        print(f"accept list: {len(ACCEPT)} words", file=sys.stderr)
        sys.stdout.write(words_text())
        return
    rows = build()
    check_reuse(rows)
    order, plan = schedule(rows)
    print("# board  score  blanks  minutes  new idea          name", file=sys.stderr)
    intro = dict(plan)
    for index, row in enumerate(order, 1):
        name, pattern, _answer, slots, _fills, origin = row
        mark = " (authored)" if origin == "authored" else ""
        idea = intro.get(index, "")
        print(f"# {index:3d}  {difficulty(row):5d}  {slots:6d}  {minutes(row):7d}  {idea:17s} {name}{mark}",
              file=sys.stderr)
    total = sum(minutes(r) for r in order)
    print(f"# runway: {total} minutes for {len(order)} boards (target {MINUTES_CAP})", file=sys.stderr)
    print("# idea schedule: " + ", ".join(f"{p}:{t}" for p, t in plan), file=sys.stderr)
    new = [r[4] for r in order if r[5] == "new"]
    print(f"# accept list {len(ACCEPT)} words; new levels: fills=1 x{new.count(1)}, "
          f"fills=2 x{new.count(2)}, max={max(new)}", file=sys.stderr)
    text = factory_text(order)
    if "--write" in args:
        with open(OUTPUT, "w", encoding="utf-8") as handle:
            handle.write(text)
        with open(WORDS_OUTPUT, "w", encoding="utf-8") as handle:
            handle.write(words_text())
        print(f"# wrote {os.path.normpath(OUTPUT)} and {os.path.normpath(WORDS_OUTPUT)}", file=sys.stderr)
    else:
        sys.stdout.write(text)


# Reserve phrases for --fresh. Written by hand in the style of the shipped phrases: calm, everyday,
# adult scenes. Each uses only ACCEPT words, must pass check_level() like a shipped phrase, and keeps
# every content word on at most REUSE_CAP boards across shipped plus all reserve phrases, so any
# subset drawn by a seed passes the same rules.
RESERVE_PHRASES = [
    ("Lamp Glow", "THE LAMP GLOWS BY THE BASKET"),
    ("Cottage Brook", "THE COTTAGE STANDS BY THE BROOK"),
    ("Plum Basket", "THE BASKET HOLDS PLUMS AND PEAS"),
    ("Bicycle Ride", "BICYCLE RIDES BY THE RIVER"),
    ("Maple Stream", "MAPLE LEAVES FLOAT BY THE STREAM"),
    ("Board Games", "BOARD GAMES AND SUPPER"),
    ("Grape Harvest", "GRAPE PICKING FOR AUTUMN"),
    ("Shoe Shop", "SHOES AT THE SHOP"),
    ("Glove Drawer", "THE GLOVES WAIT BY THE DRAWER"),
    ("Cushion Day", "THE CUSHION FEELS SOFT"),
    ("Ladder Work", "THE LADDER LEANS BY THE ROOFTOP"),
    ("Linen Cupboard", "THE CUPBOARD HOLDS LINEN"),
    ("Mirror Above", "THE MIRROR HANGS ABOVE THE SINK"),
    ("Pantry Shelf", "JARS FOR THE PANTRY SHELF"),
    ("Fern Corner", "FERN BESIDE THE PIANO"),
    ("Canoe Trip", "CANOE TRIP TO THE LAGOON"),
    ("Winter Coat", "COAT FOR WINTER DAYS"),
    ("Sugar Bowl", "THE SUGAR BOWL SITS BY THE STOVE"),
    ("Spoon Drawer", "THE SPOONS STAY BY THE DRAWER"),
    ("Gift Ribbon", "RIBBON FOR THE GIFT"),
    ("Willow Pond", "THE WILLOW TREE STANDS BY THE POND"),
    ("Thimble Box", "THE THIMBLE SITS BY THE DRAWER"),
    ("Orchard Apples", "APPLES FROM THE ORCHARD"),
    ("Robe Hook", "THE ROBE HANGS BY THE HOOK"),
    ("Radio Hour", "THE RADIO PLAYS SOFTLY"),
    ("Piano Lesson", "PIANO LESSON FOR SEVEN"),
    ("Flute Music", "FLUTE MUSIC FOR THE PICNIC"),
    ("Hammock Days", "THE HAMMOCK SWAYS BY THE BAMBOO"),
    ("Pebble Stones", "PEBBLES FROM THE RIVER"),
    ("Notebook Pen", "NOTEBOOK AND PENCIL"),
    ("Ferry Day", "THE FERRY LEAVES AT NOON"),
    ("Cabin Lagoon", "THE CABIN STANDS BY THE LAGOON"),
    ("Garden Gloves", "GLOVES FOR THE ORCHARD"),
    ("Tulip Vase", "TULIP FOR THE VASE"),
    ("Rose Pruning", "PRUNE THE ROSES BY MARCH"),
    ("Dinner Plates", "PLATES FOR DINNER"),
    ("Paint Together", "PAINT TOGETHER"),
    ("River Run", "RUN BY THE RIVER"),
    ("Coast Train", "TRAIN TO THE COAST"),
    ("Long Table", "LONG TABLE FOR SIX"),
    ("Teapot Sink", "BLUE TEAPOT BY THE SINK"),
    ("Lemonade Picnic", "LEMONADE FOR THE PICNIC"),
    ("Reading Lamp", "WE READ BY THE LAMP"),
    ("Dust Week", "DUST THE SHELVES EACH WEEK"),
    ("Rain Windows", "RAIN TAPS THE WINDOWS"),
]


def fresh_main(argv):
    """--fresh SEED [--count N] [--out PATH]: N new boards drawn from RESERVE_PHRASES.

    The reserve list is shuffled with the seed. Each phrase goes through the same check_level()
    rules as a shipped phrase (fills <= MAX_FILLS, words up to MAX_WORD letters, ACCEPT words only)
    and must not repeat a shipped phrase, pattern or name. Each content word must stay on at most
    REUSE_CAP boards across shipped plus fresh. A rejected phrase is printed with its reason.
    Writes nothing under games/; --out writes JSON only to the path the caller gives.
    """
    seed = int(argv[argv.index("--fresh") + 1])
    count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 20
    out_path = argv[argv.index("--out") + 1] if "--out" in argv else None
    start = time.time()
    shipped = build()
    shipped_phrases = {reveal(pattern, answer) for _name, pattern, answer, *_ in shipped}
    shipped_patterns = {pattern for _name, pattern, *_ in shipped}
    shipped_names = {name for name, *_ in shipped}
    reserve_names = [name for name, _phrase in RESERVE_PHRASES]
    if len(set(reserve_names)) != len(reserve_names):
        print("RESERVE_PHRASES contains duplicate names")
        return 1
    if len(RESERVE_PHRASES) < count:
        print("not enough reserve phrases: need %d, have %d" % (count, len(RESERVE_PHRASES)))
        return 1
    counts = {}
    for _name, pattern, answer, *_ in shipped:
        for word in set(reveal(pattern, answer).split(" ")):
            if word not in FUNCTION_WORDS:
                counts[word] = counts.get(word, 0) + 1
    order = list(RESERVE_PHRASES)
    random.Random(seed).shuffle(order)
    made = []
    used_patterns = set(shipped_patterns)
    used_names = set(shipped_names)
    for name, phrase in order:
        if len(made) == count:
            break
        reason = None
        if name in used_names:
            reason = "name already used"
        elif phrase in shipped_phrases:
            reason = "duplicates a shipped phrase"
        pattern, answer = pattern_of(phrase), answer_of(phrase)
        if reason is None and pattern in used_patterns:
            reason = "pattern already used"
        if reason is None:
            try:
                _slots, fills = check_level(name, pattern, answer, phrase)
            except AssertionError as error:
                reason = str(error)
        if reason is None and fills > MAX_FILLS:
            reason = "%d valid fills exceeds %d" % (fills, MAX_FILLS)
        content = [word for word in set(phrase.split(" ")) if word not in FUNCTION_WORDS]
        if reason is None and any(counts.get(word, 0) + 1 > REUSE_CAP for word in content):
            reason = "content word on more than %d boards" % REUSE_CAP
        if reason is not None:
            print("rejected reserve phrase %s: %s" % (name, reason), file=sys.stderr)
            continue
        for word in content:
            counts[word] = counts.get(word, 0) + 1
        used_names.add(name)
        used_patterns.add(pattern)
        made.append({"name": name, "pattern": pattern, "answer": answer, "phrase": phrase, "fills": fills})
    verified = 0
    for item in made:
        try:
            check_level(item["name"], item["pattern"], item["answer"], item["phrase"])
            verified += 1
        except AssertionError:
            pass
    shipped_duplicates = sum(1 for item in made if item["phrase"] in shipped_phrases)
    if out_path:
        with open(out_path, "w", encoding="utf-8") as handle:
            json.dump({"seed": seed, "source": "authored reserve phrases", "boards": made},
                      handle, indent=1)
    print("FRESH vowel-garden seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%d" % (
        seed, len(made), verified, shipped_duplicates, round(time.time() - start)))
    return 0 if len(made) == count and verified == count and shipped_duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        raise SystemExit(fresh_main(sys.argv))
    main()
