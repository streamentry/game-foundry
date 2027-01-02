# App Store Connect records

Every game here that already has an app record at Apple. **Look here before creating a record or registering a bundle ID:** use
the bundle ID and Apple ID from this table, and do not create a second record.

Read back from the App Store Connect API on 2027-01-01: 106 records, 19 of them created that day as empty placeholders
(marked "new") on the owner's request. Added on 2027-01-02, read in App Store Connect in the
browser: the placeholders Still House, Night Train Durak, Right of Way, Spark & Ore and Twin Frames (marked "new", created that day on the owner's request), and the existing
records of Lemon Court and This Big.

The owner then asked for 450 game records in total. 326 more empty placeholders were created on 2027-01-02 and are listed in
[Placeholders for ideas](#placeholders-for-ideas). Their names and Apple IDs were read back from the app list in App Store Connect that day;
bundle IDs and SKUs are as entered when each record was created. Kitchen Cassino and Erne Spotter were created that day by other runs.

## What a placeholder is

- It holds the name, bundle ID and SKU. It has no build, store text, pictures, privacy answers, price or countries.
- It is **not** permission to submit. Every release gate, hold and title check that applied before still applies.
- The name can change until the first submission, the bundle ID only until the first build is uploaded, the SKU never.
- Placeholder names are not trademark-cleared.

## A new game

1. Bundle ID `com.streamentry.<slug without hyphens>` (`app_id` in `tools/store_catalog/catalog.py`), SKU `<slug>`, primary
   language English (U.S.), full access.
2. Register the bundle ID through the API, create the record in the browser, then add a row here in the same pull request.
3. If Apple says the name is in use, use "Name: What it is", 30 characters at most, and put the same name in `docs/store/`.

## Records

| Folder                    | App Store name                 | Bundle ID                            | Apple ID   | SKU                              |
| ------------------------- | ------------------------------ | ------------------------------------ | ---------- | -------------------------------- |
| `acrostic-notes`          | Acrostic Notes                 | `com.streamentry.acrosticnotes`      | 6841286993 | `acrostic-notes`                 |
| `akari-evening`           | Akari Evening                  | `com.streamentry.akarievening`       | 6840298882 | `streamentry-akari-evening`      |
| `attention-span` (new)    | Attention Span: Merge Puzzle   | `com.streamentry.attentionspan`      | 6854801408 | `attention-span`                 |
| `backgammon-table`        | Backgammon Table: No Ads       | `com.streamentry.backgammontable`    | 6846760683 | `backgammon-table`               |
| `battleship-harbor`       | Battleship Harbor              | `com.streamentry.battleshipharbor`   | 6840298979 | `streamentry-battleship-harbor`  |
| `box-forecast`            | Box Forecast: Shut the Box     | `com.streamentry.boxforecast`        | 6854801957 | `box-forecast`                   |
| `bridge-isles`            | Bridge Isles: Hashi Puzzle     | `com.streamentry.bridgeisles`        | 6840299138 | `streamentry-bridge-isles`       |
| `cage-hearth`             | Cage Hearth                    | `com.streamentry.cagehearth`         | 6840299254 | `streamentry-cage-hearth`        |
| `canasta-table`           | Canasta Table: Offline         | `com.streamentry.canastatable`       | 6846770148 | `canasta-table`                  |
| `chalk-sixty-six`         | Chalk Sixty-Six: Schnapsen     | `com.streamentry.chalksixtysix`      | 6855403704 | `chalk-sixty-six`                |
| `checkers-porch`          | Checkers Porch: Offline        | `com.streamentry.checkersporch`      | 6842455421 | `checkers-porch`                 |
| `chess-puzzles-table`     | Chess Puzzles Table: Offline   | `com.streamentry.chesspuzzlestable`  | 6846772157 | `chess-puzzles-table`            |
| `codeword-press`          | Codeword Press: Cryptograms    | `com.streamentry.codewordpress`      | 6841287037 | `codeword-press`                 |
| `crazy-eights-table`      | Crazy Eights Table: Offline    | `com.streamentry.crazyeightstable`   | 6846762259 | `crazy-eights-table`             |
| `cribbage-table`          | Cribbage Table: Offline        | `com.streamentry.cribbagetable`      | 6841287356 | `cribbage-table`                 |
| `cutting-room` (new)      | Cutting Room: Merge Puzzle     | `com.streamentry.cuttingroom`        | 6854801437 | `cutting-room`                   |
| `daily-fill-in`           | Daily Fill-In                  | `com.streamentry.dailyfillin`        | 6841286355 | `daily-fill-in`                  |
| `daily-logic-mystery`     | Daily Logic Mystery            | `com.streamentry.dailylogicmystery`  | 6841286640 | `daily-logic-mystery`            |
| `difficult-guest`         | The Difficult Guest            | `com.streamentry.difficultguest`     | 6842236601 | `difficult-guest`                |
| `domino-quilt` (new)      | Domino Quilt: Domino Puzzle    | `com.streamentry.dominoquilt`        | 6854801870 | `domino-quilt`                   |
| `dominoes-table`          | Dominoes Table: Offline        | `com.streamentry.dominoestable`      | 6846755596 | `dominoes-table`                 |
| `dust-and-gold`           | Dust & Gold: Quiet Garden      | `com.streamentry.dustandgold`        | 6842234830 | `dust-and-gold`                  |
| `empty-boat`              | Empty Boat: River Run          | `com.streamentry.emptyboat`          | 6842235613 | `empty-boat`                     |
| `erne-spotter`            | Crosswordese: Erne Spotter     | `com.streamentry.ernespotter`        | 6855459655 | `erne-spotter`                   |
| `euchre-table`            | Euchre Table: Offline          | `com.streamentry.euchretable`        | 6846702721 | `euchre-table`                   |
| `evergrove`               | Mosselora                      | `com.streamentry.evergrove`          | 6838015597 | `GF-EVERGROVE-IOS-20261122`      |
| `every-field-once`        | Every Field Once: Road Puzzle  | `com.streamentry.everyfieldonce`     | 6855219764 | `every-field-once`               |
| `farkle-table`            | Farkle Table                   | `com.streamentry.farkletable`        | 6841286740 | `farkle-table`                   |
| `four-in-a-row-table`     | Four in a Row Table: Offline   | `com.streamentry.fourinarowtable`    | 6846748381 | `four-in-a-row-table`            |
| `freecell-table`          | FreeCell Table: No Ads         | `com.streamentry.freecelltable`      | 6846711531 | `freecell-table`                 |
| `futoshiki-terrace`       | Futoshiki Terrace              | `com.streamentry.futoshikiterrace`   | 6840299005 | `streamentry-futoshiki-terrace`  |
| `gateless-gate`           | Gateless Gate: Koan Rooms      | `com.streamentry.gatelessgate`       | 6842235626 | `gateless-gate`                  |
| `gin-rummy-table`         | Gin Rummy Table: No Ads        | `com.streamentry.ginrummytable`      | 6846735723 | `gin-rummy-table`                |
| `good-eye`                | Good Eye: Split the Shape      | `com.streamentry.goodeye`            | 6840299682 | `streamentry-good-eye`           |
| `goodnight-row`           | Goodnight Row: Lights Out      | `com.streamentry.goodnightrow`       | 6855176633 | `goodnight-row`                  |
| `half-turn`               | Half Turn: Galaxies Puzzle     | `com.streamentry.halfturn`           | 6855162114 | `half-turn`                      |
| `hanafuda-garden`         | Hanafuda Garden                | `com.streamentry.hanafudagarden`     | 6841286913 | `hanafuda-garden`                |
| `hearts-table`            | Hearts Table: Offline          | `com.streamentry.heartstable`        | 6846689784 | `hearts-table`                   |
| `heat-run` (new)          | Heat Run: Caper Merge Puzzle   | `com.streamentry.heatrun`            | 6854801530 | `heat-run`                       |
| `hidato-walk`             | Hidato Walk                    | `com.streamentry.hidatowalk`         | 6840299321 | `streamentry-hidato-walk`        |
| `hitori-grove`            | Hitori Grove                   | `com.streamentry.hitorigrove`        | 6840299337 | `streamentry-hitori-grove`       |
| `hopstitch`               | Hopstitch: Chinese Checkers    | `com.streamentry.hopstitch`          | 6853948196 | `hopstitch`                      |
| `kakuro-compass`          | Kakuro Compass: Offline        | `com.streamentry.kakurocompass`      | 6840299757 | `streamentry-kakuro-compass`     |
| `karma-ripples`           | Ripples: Cause and Effect      | `com.streamentry.karmaripples`       | 6842236104 | `karma-ripples`                  |
| `killer-sudoku-table`     | Killer Sudoku Table: Offline   | `com.streamentry.killersudokutable`  | 6846775022 | `killer-sudoku-table`            |
| `kitchen-cassino`         | Cassino Offline: Kitchen Table | `com.streamentry.kitchencassino`     | 6855424592 | `kitchen-cassino`                |
| `kropki-pairs`            | Kropki Pairs                   | `com.streamentry.kropkipairs`        | 6840299344 | `streamentry-kropki-pairs`       |
| `kuromasu-windows`        | Kuromasu Windows               | `com.streamentry.kuromasuwindows`    | 6840299733 | `streamentry-kuromasu-windows`   |
| `lacquer-river`           | Lacquer River: Chinese Chess   | `com.streamentry.lacquerriver`       | 6854219131 | `lacquer-river`                  |
| `ledger-math`             | Math Crossword Puzzle: Ledger  | `com.streamentry.ledgermath`         | 6842456006 | `ledger-math`                    |
| `lemon-court`             | Lemon Court: Rummy Tiles       | `com.streamentry.lemoncourt`         | 6854811459 | `lemon-court`                    |
| `long-acre`               | Long Acre: Dots and Boxes      | `com.streamentry.longacre`           | 6852078164 | `long-acre`                      |
| `loop-lantern`            | Loop Lantern                   | `com.streamentry.looplantern`        | 6840299895 | `streamentry-loop-lantern`       |
| `made-by-hand` (new)      | Made by Hand: Merge Puzzle     | `com.streamentry.madebyhand`         | 6854801810 | `made-by-hand`                   |
| `mancala-shore`           | Mancala Shore: Offline         | `com.streamentry.mancalashore`       | 6842456921 | `mancala-shore`                  |
| `marble-fork` (new)       | Marble Fork: Peg Solitaire     | `com.streamentry.marblefork`         | 6854802047 | `marble-fork`                    |
| `matchstick-post` (new)   | Matchstick Post: Math Puzzle   | `com.streamentry.matchstickpost`     | 6854801996 | `matchstick-post`                |
| `millpond`                | Millpond: Nine Men's Morris    | `com.streamentry.millpond`           | 6853948540 | `millpond`                       |
| `mind-the-piano`          | Mind the Piano: Slide Puzzle   | `com.streamentry.mindthepiano`       | 6854301839 | `mind-the-piano`                 |
| `mine-sweep-table`        | Minesweeper Table: No Ads      | `com.streamentry.minesweeptable`     | 6846751544 | `mine-sweep-table`               |
| `monsoon-arcology`        | Monsoon Arcology               | `com.streamentry.monsoonarcology`    | 6840933359 | `GF-MONSOONARCOLOGY-IOS`         |
| `night-train-durak` (new) | Durak Offline: Night Train     | `com.streamentry.nighttraindurak`    | 6855338153 | `night-train-durak`              |
| `nonogram-canvas`         | Nonogram Canvas: Offline       | `com.streamentry.nonogramcanvas`     | 6840299854 | `streamentry-nonogram-canvas`    |
| `note-and-dissolve`       | Note & Dissolve                | `com.streamentry.noteanddissolve`    | 6842235354 | `note-and-dissolve`              |
| `number-pyramid`          | Number Pyramid: Sum Stack      | `com.streamentry.numberpyramid`      | 6840300200 | `streamentry-number-pyramid`     |
| `numberlink-paths`        | Numberlink Paths               | `com.streamentry.numberlinkpaths`    | 6840300222 | `streamentry-numberlink-paths`   |
| `nurikabe-bay`            | Nurikabe Bay                   | `com.streamentry.nurikabebay`        | 6840300266 | `streamentry-nurikabe-bay`       |
| `odd-bloom`               | Odd Bloom                      | `com.streamentry.oddbloom`           | 6840300322 | `streamentry-odd-bloom`          |
| `one-path`                | One Path: Graph Puzzles        | `com.streamentry.onepath`            | 6840300553 | `streamentry-one-path`           |
| `orbit-decay`             | Orbit Decay: Merge Lab         | `com.streamentry.orbitdecay`         | 6840933243 | `GF-ORBITDECAY-IOS`              |
| `persimmon-go`            | Persimmon Go: 9x9 Board Game   | `com.streamentry.persimmongo`        | 6853947627 | `persimmon-go`                   |
| `phrasebridge` (new)      | Phrasebridge: Word Chain       | `com.streamentry.phrasebridge`       | 6854802206 | `phrasebridge`                   |
| `phraseframe` (new)       | Phraseframe: Rebus Puzzles     | `com.streamentry.phraseframe`        | 6854802095 | `phraseframe`                    |
| `pinochle-parlor`         | Pinochle Parlor: Offline       | `com.streamentry.pinochleparlor`     | 6841287404 | `pinochle-parlor`                |
| `pipe-garden`             | Pipe Garden: Flow Tiles        | `com.streamentry.pipegarden`         | 6840300307 | `streamentry-pipe-garden`        |
| `pneuma`                  | Pneuma: Paper Kite             | `com.streamentry.pneuma`             | 6842235142 | `pneuma`                         |
| `pocket-atlas` (new)      | Pocket Atlas: Offline Puzzles  | `com.streamentry.pocketatlas`        | 6854800355 | `pocket-atlas`                   |
| `porcelain-studio` (new)  | Porcelain Studio               | `com.streamentry.porcelainstudio`    | 6854798026 | `porcelain-studio`               |
| `prop-and-cop`            | Solo Whist: Prop & Cop         | `com.streamentry.propandcop`         | 6854955651 | `prop-and-cop`                   |
| `puffin-pier`             | Puffin Pier: Air Hockey        | `com.streamentry.puffinpier`         | 6854577346 | `puffin-pier`                    |
| `pumpkin-cellar`          | Pumpkin Cellar: Push Puzzle    | `com.streamentry.pumpkincellar`      | 6854992104 | `pumpkin-cellar`                 |
| `pyramid-table`           | Pyramid Table: Solitaire       | `com.streamentry.pyramidtable`       | 6846721044 | `pyramid-table`                  |
| `queen-and-cover`         | Carrom Offline: Queen & Cover  | `com.streamentry.queenandcover`      | 6855067360 | `queen-and-cover`                |
| `quiet-camp`              | Quiet Camp                     | `com.streamentry.quietcamp`          | 6840300702 | `streamentry-quiet-camp`         |
| `quiet-shot`              | Quiet Shot                     | `com.streamentry.quietshot`          | 6840300705 | `streamentry-quiet-shot`         |
| `rain-garden` (new)       | Rain Garden: Draw Water Puzzle | `com.streamentry.raingarden`         | 6854800471 | `rain-garden`                    |
| `region-digits`           | Region Digits: Suguru Puzzle   | `com.streamentry.regiondigits`       | 6855359588 | `suguru-courtyard`               |
| `renzoku-meadow`          | Renzoku Meadow                 | `com.streamentry.renzokumeadow`      | 6840300821 | `streamentry-renzoku-meadow`     |
| `reversi-table`           | Reversi Table: Offline         | `com.streamentry.reversitable`       | 6851992769 | `reversi-table`                  |
| `ricochet-cove` (new)     | Ricochet Cove                  | `com.streamentry.ricochetcove`       | 6854800729 | `ricochet-cove`                  |
| `right-of-way` (new)      | Right of Way: Merge Puzzle     | `com.streamentry.rightofway`         | 6855340842 | `right-of-way`                   |
| `ripple-rooms`            | Ripple Rooms                   | `com.streamentry.ripplerooms`        | 6840300629 | `streamentry-ripple-rooms`       |
| `rooftop-two`             | Big 2 Offline: Rooftop Two     | `com.streamentry.rooftoptwo`         | 6855036684 | `rooftop-two`                    |
| `second-arrow`            | The Second Arrow               | `com.streamentry.secondarrow`        | 6842235097 | `second-arrow`                   |
| `shikaku-garden`          | Shikaku Garden: Box Logic      | `com.streamentry.shikakugarden`      | 6840299526 | `streamentry-shikaku-garden`     |
| `sixgate`                 | Sixgate: Ludo                  | `com.streamentry.sixgate`            | 6854563361 | `sixgate`                        |
| `skyline-steps`           | Skyline Steps                  | `com.streamentry.skylinesteps`       | 6840300869 | `streamentry-skyline-steps`      |
| `sliding-tiles`           | Sliding Tiles: Quiet Slide     | `com.streamentry.slidingtiles`       | 6840301246 | `streamentry-sliding-tiles`      |
| `slowstep`                | Slowstep: Ink Walks            | `com.streamentry.slowstep`           | 6842236429 | `slowstep`                       |
| `spades-table`            | Spades Table: Offline          | `com.streamentry.spadestable`        | 6846689756 | `spades-table`                   |
| `spark-and-ore` (new)     | Spark & Ore                    | `com.streamentry.sparkandore`        | 6855340873 | `spark-and-ore`                  |
| `star-atlas`              | Star Atlas: Queens Puzzle      | `com.streamentry.staratlas`          | 6840301027 | `streamentry-star-atlas`         |
| `stickwright` (new)       | Stickwright: Matchstick Puzzle | `com.streamentry.stickwright`        | 6854802246 | `stickwright`                    |
| `still-house` (new)       | Still House: Heyawake Puzzle   | `com.streamentry.stillhouse`         | 6855338135 | `still-house`                    |
| `stillness-detective`     | Stillness Detective            | `com.streamentry.stillnessdetective` | 6842236316 | `stillness-detective`            |
| `stomplands`              | Stomplands                     | `com.streamentry.stomplands`         | 6840933609 | `GF-STOMPLANDS-IOS`              |
| `stone-passage` (new)     | Stone Passage                  | `com.streamentry.stonepassage`       | 6854800824 | `stone-passage`                  |
| `takuzu-lab`              | Takuzu Lab: Binary Puzzle      | `com.streamentry.takuzulab`          | 6840301583 | `streamentry-takuzu-lab`         |
| `tangram-atelier`         | Tangram Atelier: Shape Puzzle  | `com.streamentry.tangramatelier`     | 6842456618 | `tangram-atelier`                |
| `ten-pair-table`          | Ten Pair: Offline              | `com.streamentry.tenpairtable`       | 6846759209 | `ten-pair-table`                 |
| `thermometer-studio`      | Thermometer Studio             | `com.streamentry.thermometerstudio`  | 6840301650 | `streamentry-thermometer-studio` |
| `this-big`                | This Big: Liar's Dice          | `com.streamentry.thisbig`            | 6854832961 | `com.streamentry.thisbig`        |
| `tile-relay` (new)        | Tile Relay: Mahjong Connect    | `com.streamentry.tilerelay`          | 6854802453 | `tile-relay`                     |
| `tripeaks-table`          | TriPeaks Table: Offline        | `com.streamentry.tripeakstable`      | 6846724131 | `tripeaks-table`                 |
| `turncoat-shogi`          | Turncoat Shogi: Japanese Chess | `com.streamentry.turncoatshogi`      | 6854015651 | `turncoat-shogi`                 |
| `twin-frames` (new)       | Twin Frames                    | `com.streamentry.twinframes`         | 6855340675 | `twin-frames`                    |
| `twin-target` (new)       | Twin Target: Number Puzzle     | `com.streamentry.twintarget`         | 6854802602 | `twin-target`                    |
| `unfollow`                | UNFOLLOW: Let Them Go          | `com.streamentry.unfollow`           | 6840959152 | `unfollow`                       |
| `vowel-garden`            | Vowel Garden                   | `com.streamentry.vowelgarden`        | 6840301785 | `streamentry-vowel-garden`       |
| `wake-the-cat`            | Wake the Cat: Mirror Puzzle    | `com.streamentry.wakethecat`         | 6854855551 | `wake-the-cat`                   |
| `whimwood` (new)          | Whimwood: Wooden Jigsaws       | `com.streamentry.whimwood`           | 6854802708 | `whimwood`                       |
| `word-ladder-lane`        | Word Ladder Lane               | `com.streamentry.wordladderlane`     | 6840301964 | `streamentry-word-ladder-lane`   |
| `word-search-shores`      | Large Print Word Search Shores | `com.streamentry.wordsearchshores`   | 6840302076 | `streamentry-word-search-shores` |
| `word-square-studio`      | Word Square Studio             | `com.streamentry.wordsquarestudio`   | 6840301933 | `streamentry-word-square-studio` |
| `yatzy-veranda`           | Yatzy Veranda: Offline         | `com.streamentry.yatzyveranda`       | 6842456089 | `yatzy-veranda`                  |

## Placeholders for ideas

Empty records for ideas from `docs/ideas/idea-registry.csv` that have no folder in `games/`. Demand is not validated. When one is built,
use the record below and move its row to the table above. Submitting similar games can be rejected as spam (guideline 4.3(a)), so
check the overlap with the released games first.

| Slug                     | App Store name                 | Bundle ID                              | Apple ID   | SKU                      |
| ------------------------ | ------------------------------ | -------------------------------------- | ---------- | ------------------------ |
| `accordion-row`          | Accordion Row: Solitaire       | `com.streamentry.accordionrow`         | 6855409343 | `accordion-row`          |
| `affix-factory`          | Affix Factory: Word Parts      | `com.streamentry.affixfactory`         | 6855361919 | `affix-factory`          |
| `after-hours-blueprint`  | After Hours: Heist Blueprint   | `com.streamentry.afterhoursblueprint`  | 6855367559 | `after-hours-blueprint`  |
| `alquerque-court`        | Alquerque Court: Board Game    | `com.streamentry.alquerquecourt`       | 6855365229 | `alquerque-court`        |
| `ant-gallery`            | Ant Gallery: Colony Sim        | `com.streamentry.antgallery`           | 6855508977 | `ant-gallery`            |
| `apiary-year`            | Apiary Year: Beekeeping        | `com.streamentry.apiaryyear`           | 6855367557 | `apiary-year`            |
| `apothecarys-error`      | Apothecary's Error: Mystery    | `com.streamentry.apothecaryserror`     | 6855508854 | `apothecarys-error`      |
| `approach-vector`        | Approach Vector: Air Traffic   | `com.streamentry.approachvector`       | 6855493028 | `approach-vector`        |
| `arrow-clue`             | Arrow Clue: Swedish Crossword  | `com.streamentry.arrowclue`            | 6855423753 | `arrow-clue`             |
| `arrow-hollow`           | Arrow Hollow: Yajilin Loops    | `com.streamentry.arrowhollow`          | 6855406768 | `arrow-hollow`           |
| `attic-rain`             | Attic Rain: Sound Toy          | `com.streamentry.atticrain`            | 6855504529 | `attic-rain`             |
| `azulejo-wall`           | Azulejo Wall: Tile Draft       | `com.streamentry.azulejowall`          | 6855421730 | `azulejo-wall`           |
| `backyard-cornhole`      | Backyard Cornhole: Toss        | `com.streamentry.backyardcornhole`     | 6855435472 | `backyard-cornhole`      |
| `baize-snooker`          | Baize: Offline Snooker         | `com.streamentry.baizesnooker`         | 6855361921 | `baize-snooker`          |
| `balut-veranda`          | Balut Veranda: Dice            | `com.streamentry.balutveranda`         | 6855419299 | `balut-veranda`          |
| `bank-shot-alley`        | Bank Shot Alley: Ricochet      | `com.streamentry.bankshotalley`        | 6855433538 | `bank-shot-alley`        |
| `barrel-timing`          | Barrel Timing: Surfing         | `com.streamentry.barreltiming`         | 6855491100 | `barrel-timing`          |
| `baseline-tour`          | Baseline Tour: Tennis Career   | `com.streamentry.baselinetour`         | 6855440591 | `baseline-tour`          |
| `basement-table-tennis`  | Basement Table Tennis          | `com.streamentry.basementtabletennis`  | 6855436926 | `basement-table-tennis`  |
| `bearing-and-riddle`     | Bearing and Riddle: Map Hunt   | `com.streamentry.bearingandriddle`     | 6855367533 | `bearing-and-riddle`     |
| `beat-hedge`             | Beat Hedge: Rhythm Runner      | `com.streamentry.beathedge`            | 6855429824 | `beat-hedge`             |
| `belote-terrace`         | Belote Terrace: Offline        | `com.streamentry.beloteterrace`        | 6855405356 | `belote-terrace`         |
| `bezique-salon`          | Bezique Salon: Offline         | `com.streamentry.beziquesalon`         | 6855405233 | `bezique-salon`          |
| `big-grid-words`         | Big Grid Words: Word Hunt      | `com.streamentry.biggridwords`         | 6855424245 | `big-grid-words`         |
| `billabong-patience`     | Billabong Patience: Solitaire  | `com.streamentry.billabongpatience`    | 6855410395 | `billabong-patience`     |
| `birdsong-quiz`          | Birdsong Quiz: Learn by Ear    | `com.streamentry.birdsongquiz`         | 6855363037 | `birdsong-quiz`          |
| `blue-line`              | Blue Line: Hockey Manager      | `com.streamentry.blueline`             | 6855442054 | `blue-line`              |
| `board-and-clock`        | Board and Clock: Chess Life    | `com.streamentry.boardandclock`        | 6855491526 | `board-and-clock`        |
| `boardwalk-alley`        | Boardwalk Alley: Roll and Aim  | `com.streamentry.boardwalkalley`       | 6855438573 | `boardwalk-alley`        |
| `bone-by-bone`           | Bone by Bone: Anatomy Quiz     | `com.streamentry.bonebybone`           | 6855510157 | `bone-by-bone`           |
| `booked`                 | Booked: Wrestling Shows        | `com.streamentry.booked`               | 6855441481 | `booked`                 |
| `botanical-pairs`        | Botanical Pairs: Memory Match  | `com.streamentry.botanicalpairs`       | 6855359558 | `botanical-pairs`        |
| `box-crane`              | Box Crane: Container Port      | `com.streamentry.boxcrane`             | 6855493929 | `box-crane`              |
| `brass-flipper`          | Brass Flipper: Pinball         | `com.streamentry.brassflipper`         | 6855434794 | `brass-flipper`          |
| `breakaway`              | Breakaway: Cycling Director    | `com.streamentry.breakaway`            | 6855441179 | `breakaway`              |
| `briscola-piazza`        | Briscola Piazza: Offline       | `com.streamentry.briscolapiazza`       | 6855406120 | `briscola-piazza`        |
| `broad-brush`            | Broad Brush: Color by Number   | `com.streamentry.broadbrush`           | 6855359060 | `broad-brush`            |
| `broadside`              | Broadside: Pirate Tactics      | `com.streamentry.broadside`            | 6855498342 | `broadside`              |
| `bucket-brigade`         | Bucket Brigade: Catch          | `com.streamentry.bucketbrigade`        | 6855432772 | `bucket-brigade`         |
| `bumper-marble`          | Bumper Marble: Angle Puzzle    | `com.streamentry.bumpermarble`         | 6855366220 | `bumper-marble`          |
| `bunco-evening`          | Bunco Evening: Dice Party      | `com.streamentry.buncoevening`         | 6855416153 | `bunco-evening`          |
| `by-touch-and-sound`     | By Touch and Sound: Safe Dial  | `com.streamentry.bytouchandsound`      | 6855508325 | `by-touch-and-sound`     |
| `cagework`               | Cagework: Arithmetic Grid      | `com.streamentry.cagework`             | 6855407809 | `cagework`               |
| `campfire-stew`          | Campfire Stew: Calm Night      | `com.streamentry.campfirestew`         | 6855504464 | `campfire-stew`          |
| `campsite-trees`         | Campsite Trees: Tents Logic    | `com.streamentry.campsitetrees`        | 6855406670 | `campsite-trees`         |
| `canfield-lodge`         | Canfield Lodge: Solitaire      | `com.streamentry.canfieldlodge`        | 6855409207 | `canfield-lodge`         |
| `capstone-road`          | Capstone Road: Board Game      | `com.streamentry.capstoneroad`         | 6855413683 | `capstone-road`          |
| `captain-and-crew`       | Captain and Crew: Dice         | `com.streamentry.captainandcrew`       | 6855419037 | `captain-and-crew`       |
| `caravan-wells`          | Caravan Wells: Desert Trek     | `com.streamentry.caravanwells`         | 6855497040 | `caravan-wells`          |
| `cassino-table`          | Cassino Table: Fishing Cards   | `com.streamentry.cassinotable`         | 6855362498 | `cassino-table`          |
| `castle-on-paper`        | Castle on Paper: Dice          | `com.streamentry.castleonpaper`        | 6855418748 | `castle-on-paper`        |
| `castle-walls`           | Castle Walls: Solitaire        | `com.streamentry.castlewalls`          | 6855410339 | `castle-walls`           |
| `cat-on-the-quilt`       | Cat on the Quilt: Patterns     | `com.streamentry.catonthequilt`        | 6855422986 | `cat-on-the-quilt`       |
| `catalog-hall`           | Catalog Hall: Library Sim      | `com.streamentry.cataloghall`          | 6855501922 | `catalog-hall`           |
| `catapult-yard`          | Catapult Yard: Siege           | `com.streamentry.catapultyard`         | 6855496284 | `catapult-yard`          |
| `cave-glider`            | Cave Glider: Hold to Rise      | `com.streamentry.caveglider`           | 6855430938 | `cave-glider`            |
| `ceiling-walk`           | Ceiling Walk: Gravity Flip     | `com.streamentry.ceilingwalk`          | 6855430137 | `ceiling-walk`           |
| `chairlift`              | Chairlift: Ski Resort          | `com.streamentry.chairlift`            | 6855500693 | `chairlift`              |
| `chalk-gallows`          | Chalk Gallows: Word Guess      | `com.streamentry.chalkgallows`         | 6855424534 | `chalk-gallows`          |
| `chaturanga-court`       | Chaturanga Court: Old Chess    | `com.streamentry.chaturangacourt`      | 6855414548 | `chaturanga-court`       |
| `checker-cab`            | Checker Cab: Taxi Dispatch     | `com.streamentry.checkercab`           | 6855493482 | `checker-cab`            |
| `chicken-foot-yard`      | Chicken Foot Yard: Dominoes    | `com.streamentry.chickenfootyard`      | 6855419903 | `chicken-foot-yard`      |
| `cipher-desk`            | Cipher Desk: Morse and Codes   | `com.streamentry.cipherdesk`           | 6855362515 | `cipher-desk`            |
| `city-on-paper`          | City on Paper: Roll and Write  | `com.streamentry.cityonpaper`          | 6855416846 | `city-on-paper`          |
| `clockface-patience`     | Clockface Patience             | `com.streamentry.clockfacepatience`    | 6855409604 | `clockface-patience`     |
| `cluster-clear`          | Cluster Clear: Color Groups    | `com.streamentry.clusterclear`         | 6855365399 | `cluster-clear`          |
| `coil-garden`            | Coil Garden: Retro Snake       | `com.streamentry.coilgarden`           | 6855426320 | `coil-garden`            |
| `coins-of-the-world`     | Coins of the World: Money Quiz | `com.streamentry.coinsoftheworld`      | 6855509917 | `coins-of-the-world`     |
| `composer-by-ear`        | Composer by Ear: Music Quiz    | `com.streamentry.composerbyear`        | 6855364361 | `composer-by-ear`        |
| `corner-florist`         | Corner Florist: Bouquets       | `com.streamentry.cornerflorist`        | 6855503698 | `corner-florist`         |
| `corner-pocket-pool`     | Corner Pocket: Offline Pool    | `com.streamentry.cornerpocketpool`     | 6855360263 | `corner-pocket-pool`     |
| `country-lane`           | Country Lane: Loop Logic       | `com.streamentry.countrylane`          | 6855406700 | `country-lane`           |
| `countryside-tiles`      | Countryside Tiles: Build       | `com.streamentry.countrysidetiles`     | 6855420978 | `countryside-tiles`      |
| `crate-of-vinyl`         | Crate of Vinyl: Record Dig     | `com.streamentry.crateofvinyl`         | 6855505241 | `crate-of-vinyl`         |
| `cross-examine`          | Cross Examine: Courtroom       | `com.streamentry.crossexamine`         | 6855507274 | `cross-examine`          |
| `cross-stitch-parlor`    | Cross-Stitch Parlor: Calm      | `com.streamentry.crossstitchparlor`    | 6855364543 | `cross-stitch-parlor`    |
| `crown-and-acre`         | Crown and Acre: Dominoes       | `com.streamentry.crownandacre`         | 6855421605 | `crown-and-acre`         |
| `crux-route`             | Crux Route: Climbing Puzzle    | `com.streamentry.cruxroute`            | 6855366791 | `crux-route`             |
| `cryptic-coach`          | Cryptic Coach: Crossword Clues | `com.streamentry.crypticcoach`         | 6855360140 | `cryptic-coach`          |
| `cup-bounce`             | Cup Bounce: Trick Shots        | `com.streamentry.cupbounce`            | 6855438511 | `cup-bounce`             |
| `curbside`               | Curbside: Parallel Parking     | `com.streamentry.curbside`             | 6855491675 | `curbside`               |
| `dama-bazaar`            | Dama Bazaar: Turkish Draughts  | `com.streamentry.damabazaar`           | 6855414196 | `dama-bazaar`            |
| `dead-drop`              | Dead Drop: Cold War Story      | `com.streamentry.deaddrop`             | 6855507736 | `dead-drop`              |
| `dead-slow`              | Dead Slow: Harbor Docking      | `com.streamentry.deadslow`             | 6855492369 | `dead-slow`              |
| `decade-quiz`            | Decade Quiz: Nostalgia Trivia  | `com.streamentry.decadequiz`           | 6855360194 | `decade-quiz`            |
| `deep-hull`              | Deep Hull: Oxygen Survival     | `com.streamentry.deephull`             | 6855497054 | `deep-hull`              |
| `derelict-deck`          | Derelict Deck: Squad Tactics   | `com.streamentry.derelictdeck`         | 6855497338 | `derelict-deck`          |
| `dino-park-on-paper`     | Dino Park on Paper: Dice       | `com.streamentry.dinoparkonpaper`      | 6855417940 | `dino-park-on-paper`     |
| `doppelkopf-barn`        | Doppelkopf Barn: Offline       | `com.streamentry.doppelkopfbarn`       | 6855405875 | `doppelkopf-barn`        |
| `double-nine-havana`     | Double Nine Havana: Dominoes   | `com.streamentry.doubleninehavana`     | 6855420211 | `double-nine-havana`     |
| `drafted-dice`           | Drafted Dice: Dungeon Delve    | `com.streamentry.drafteddice`          | 6855498008 | `drafted-dice`           |
| `dugout-cards`           | Dugout Cards: Baseball         | `com.streamentry.dugoutcards`          | 6855439948 | `dugout-cards`           |
| `dungeon-on-paper`       | Dungeon on Paper: Roll, Write  | `com.streamentry.dungeononpaper`       | 6855417083 | `dungeon-on-paper`       |
| `dust-landing`           | Dust Landing: Moon Lander      | `com.streamentry.dustlanding`          | 6855429022 | `dust-landing`           |
| `eight-harbors`          | Eight Harbors: Solitaire       | `com.streamentry.eightharbors`         | 6855409864 | `eight-harbors`          |
| `evidence-bench`         | Evidence Bench: Forensics      | `com.streamentry.evidencebench`        | 6855506898 | `evidence-bench`         |
| `fairway-cards`          | Fairway Cards: Golf Solitaire  | `com.streamentry.fairwaycards`         | 6855408819 | `fairway-cards`          |
| `fan-and-lace`           | Fan and Lace: Solitaire        | `com.streamentry.fanandlace`           | 6855410290 | `fan-and-lace`           |
| `fanorona-shore`         | Fanorona Shore: Board Game     | `com.streamentry.fanoronashore`        | 6855364888 | `fanorona-shore`         |
| `fantasy-gamebook`       | Fantasy Gamebook: Ember Road   | `com.streamentry.fantasygamebook`      | 6855508171 | `fantasy-gamebook`       |
| `fencepost-race`         | Fencepost Race: Wall Maze      | `com.streamentry.fencepostrace`        | 6855412673 | `fencepost-race`         |
| `fill-and-count`         | Fill and Count: Mosaic Logic   | `com.streamentry.fillandcount`         | 6855407497 | `fill-and-count`         |
| `fillomino-fields`       | Fillomino Fields: Logic Puzzle | `com.streamentry.fillominofields`      | 6855360504 | `fillomino-fields`       |
| `firebox`                | Firebox: Steam Locomotive      | `com.streamentry.firebox`              | 6855492359 | `firebox`                |
| `first-snow`             | First Snow: Plow Route         | `com.streamentry.firstsnow`            | 6855493740 | `first-snow`             |
| `five-card-dojo`         | Five Card Dojo: Move Duel      | `com.streamentry.fivecarddojo`         | 6855412944 | `five-card-dojo`         |
| `five-hundred-table`     | Five Hundred Table: Offline    | `com.streamentry.fivehundredtable`     | 6855404487 | `five-hundred-table`     |
| `fold-by-fold`           | Fold by Fold: Origami Puzzle   | `com.streamentry.foldbyfold`           | 6855366813 | `fold-by-fold`           |
| `formation-dawn`         | Formation Dawn: Arcade         | `com.streamentry.formationdawn`        | 6855427424 | `formation-dawn`         |
| `forty-lanterns`         | Forty Lanterns: Solitaire      | `com.streamentry.fortylanterns`        | 6855408887 | `forty-lanterns`         |
| `fossil-dig`             | Fossil Dig: Museum Curator     | `com.streamentry.fossildig`            | 6855502523 | `fossil-dig`             |
| `four-aces-left`         | Four Aces Left: Solitaire      | `com.streamentry.fouracesleft`         | 6855411060 | `four-aces-left`         |
| `four-by-four`           | Four by Four: Category Groups  | `com.streamentry.fourbyfour`           | 6855425253 | `four-by-four`           |
| `four-color-dice`        | Four Color Dice: Fill Rows     | `com.streamentry.fourcolordice`        | 6855419926 | `four-color-dice`        |
| `fourth-and-two`         | Fourth and Two: Play Caller    | `com.streamentry.fourthandtwo`         | 6855442321 | `fourth-and-two`         |
| `fox-and-geese-green`    | Fox and Geese Green            | `com.streamentry.foxandgeesegreen`     | 6855364854 | `fox-and-geese-green`    |
| `french-tarot-table`     | French Tarot Table: Offline    | `com.streamentry.frenchtarottable`     | 6855361228 | `french-tarot-table`     |
| `front-office-hoops`     | Front Office Hoops: Manager    | `com.streamentry.frontofficehoops`     | 6855439645 | `front-office-hoops`     |
| `frost-floor`            | Frost Floor: Sliding Maze      | `com.streamentry.frostfloor`           | 6855364852 | `frost-floor`            |
| `gallery-quiz`           | Gallery Quiz: Art and Artists  | `com.streamentry.galleryquiz`          | 6855364399 | `gallery-quiz`           |
| `gear-mesh`              | Gear Mesh: Clockwork Puzzle    | `com.streamentry.gearmesh`             | 6855364005 | `gear-mesh`              |
| `gem-counter`            | Gem Counter: Card Draft        | `com.streamentry.gemcounter`           | 6855422788 | `gem-counter`            |
| `glasshouse-orders`      | Glasshouse Orders: Nursery     | `com.streamentry.glasshouseorders`     | 6855367619 | `glasshouse-orders`      |
| `glyph-and-mural`        | Glyph and Mural: Translate     | `com.streamentry.glyphandmural`        | 6855367641 | `glyph-and-mural`        |
| `go-stop-flowers`        | Go-Stop Flowers: Hwatu         | `com.streamentry.gostopflowers`        | 6855363035 | `go-stop-flowers`        |
| `gongfu-hour`            | Gongfu Hour: Tea Ceremony      | `com.streamentry.gongfuhour`           | 6855504788 | `gongfu-hour`            |
| `gravel-bocce`           | Gravel Bocce: Petanque         | `com.streamentry.gravelbocce`          | 6855361069 | `gravel-bocce`           |
| `gravel-strip`           | Gravel Strip: Bush Plane       | `com.streamentry.gravelstrip`          | 6855492792 | `gravel-strip`           |
| `greedy-pig-farm`        | Greedy Pig Farm: Dice          | `com.streamentry.greedypigfarm`        | 6855415595 | `greedy-pig-farm`        |
| `greenhouse-on-paper`    | Greenhouse on Paper: Dice      | `com.streamentry.greenhouseonpaper`    | 6855417570 | `greenhouse-on-paper`    |
| `halma-square`           | Halma Square: Offline          | `com.streamentry.halmasquare`          | 6855366114 | `halma-square`           |
| `hangul-blocks`          | Hangul Blocks: Syllables       | `com.streamentry.hangulblocks`         | 6855363864 | `hangul-blocks`          |
| `harbor-lanes`           | Harbor Lanes: Ship Traffic     | `com.streamentry.harborlanes`          | 6855493273 | `harbor-lanes`           |
| `hedge-maze-defense`     | Hedge Maze Defense: Offline    | `com.streamentry.hedgemazedefense`     | 6855366876 | `hedge-maze-defense`     |
| `hedge-skirmish`         | Hedge Skirmish: Tactics        | `com.streamentry.hedgeskirmish`        | 6855496400 | `hedge-skirmish`         |
| `hex-crossing`           | Hex Crossing: Connection Game  | `com.streamentry.hexcrossing`          | 6855364402 | `hex-crossing`           |
| `hexfield-sweep`         | Hexfield Sweep: No Guess       | `com.streamentry.hexfieldsweep`        | 6855407472 | `hexfield-sweep`         |
| `hilltop-mortars`        | Hilltop Mortars: Artillery     | `com.streamentry.hilltopmortars`       | 6855433096 | `hilltop-mortars`        |
| `history-in-order`       | History in Order: Timeline     | `com.streamentry.historyinorder`       | 6855363584 | `history-in-order`       |
| `hnefatafl-hall`         | Hnefatafl Hall: Viking Chess   | `com.streamentry.hnefataflhall`        | 6855364359 | `hnefatafl-hall`         |
| `hog-line-curling`       | Hog Line: Ice Curling          | `com.streamentry.hoglinecurling`       | 6855361575 | `hog-line-curling`       |
| `honeycomb-trail`        | Honeycomb Trail: Hex Path      | `com.streamentry.honeycombtrail`       | 6855407650 | `honeycomb-trail`        |
| `hoop-and-mallet`        | Hoop and Mallet: Croquet       | `com.streamentry.hoopandmallet`        | 6855438219 | `hoop-and-mallet`        |
| `ink-and-breath`         | Ink and Breath: Calligraphy    | `com.streamentry.inkandbreath`         | 6855503567 | `ink-and-breath`         |
| `islands-on-paper`       | Islands on Paper: Dice         | `com.streamentry.islandsonpaper`       | 6855419083 | `islands-on-paper`       |
| `jackknife`              | Jackknife: Trailer Backing     | `com.streamentry.jackknife`            | 6855491470 | `jackknife`              |
| `janggi-palace`          | Janggi Palace: Korean Chess    | `com.streamentry.janggipalace`         | 6855362975 | `janggi-palace`          |
| `kanji-parts`            | Kanji Parts: Radical Puzzle    | `com.streamentry.kanjiparts`           | 6855363896 | `kanji-parts`            |
| `knit-row-puzzle`        | Knit Row: Stitch Puzzle        | `com.streamentry.knitrowpuzzle`        | 6855367531 | `knit-row-puzzle`        |
| `knot-steps`             | Knot Steps: Learn to Tie       | `com.streamentry.knotsteps`            | 6855363791 | `knot-steps`             |
| `koi-hour`               | Koi Hour: Offline Pond         | `com.streamentry.koihour`              | 6855366872 | `koi-hour`               |
| `konane-stones`          | Konane Stones: Hawaii Board    | `com.streamentry.konanestones`         | 6855365397 | `konane-stones`          |
| `laid-path`              | Laid Path: Tile Defense        | `com.streamentry.laidpath`             | 6855495989 | `laid-path`              |
| `lane-four`              | Lane Four: Swim Strategy       | `com.streamentry.lanefour`             | 6855490351 | `lane-four`              |
| `leaded-light`           | Leaded Light: Stained Glass    | `com.streamentry.leadedlight`          | 6855365257 | `leaded-light`           |
| `leaf-and-bark`          | Leaf and Bark: Tree Quiz       | `com.streamentry.leafandbark`          | 6855363894 | `leaf-and-bark`          |
| `ledge-up`               | Ledge Up: One Thumb Climb      | `com.streamentry.ledgeup`              | 6855429624 | `ledge-up`               |
| `letter-sprint`          | Letter Sprint: Solo Tiles      | `com.streamentry.lettersprint`         | 6855425327 | `letter-sprint`          |
| `lift-shaft-spy`         | Lift Shaft Spy: Arcade         | `com.streamentry.liftshaftspy`         | 6855432389 | `lift-shaft-spy`         |
| `lighthouse-nine`        | Lighthouse Nine: Mystery       | `com.streamentry.lighthousenine`       | 6855506578 | `lighthouse-nine`        |
| `lilypad-crossing`       | Lilypad Crossing: Arcade       | `com.streamentry.lilypadcrossing`      | 6855427820 | `lilypad-crossing`       |
| `line-nine`              | Line Nine: City Bus            | `com.streamentry.linenine`             | 6855493362 | `line-nine`              |
| `locked-study`           | Locked Study: Text Escape      | `com.streamentry.lockedstudy`          | 6855367587 | `locked-study`           |
| `logic-gate-bench`       | Logic Gate Bench: Circuits     | `com.streamentry.logicgatebench`       | 6855363131 | `logic-gate-bench`       |
| `lone-knight`            | Lone Knight: Chess Roguelike   | `com.streamentry.loneknight`           | 6855495092 | `lone-knight`            |
| `lone-settler`           | Lone Settler: Hex Island       | `com.streamentry.lonesettler`          | 6855423461 | `lone-settler`           |
| `long-table-shuffle`     | Long Table: Shuffleboard       | `com.streamentry.longtableshuffle`     | 6855361230 | `long-table-shuffle`     |
| `loosen-the-panel`       | Loosen the Panel: Screws       | `com.streamentry.loosenthepanel`       | 6855366230 | `loosen-the-panel`       |
| `low-three`              | Low Three: Dice Nerve          | `com.streamentry.lowthree`             | 6855419717 | `low-three`              |
| `magnet-grid`            | Magnet Grid: Polarity Puzzle   | `com.streamentry.magnetgrid`           | 6855360224 | `magnet-grid`            |
| `mahjong-card-trainer`   | Mahjong Card Trainer: American | `com.streamentry.mahjongcardtrainer`   | 6855361184 | `mahjong-card-trainer`   |
| `mainspring`             | Mainspring: Watchmaker         | `com.streamentry.mainspring`           | 6855501941 | `mainspring`             |
| `makruk-pavilion`        | Makruk Pavilion: Thai Chess    | `com.streamentry.makrukpavilion`       | 6855362627 | `makruk-pavilion`        |
| `marble-shove`           | Marble Shove: Push Arena       | `com.streamentry.marbleshove`          | 6855412823 | `marble-shove`           |
| `matador-sevens`         | Matador Sevens: Dominoes       | `com.streamentry.matadorsevens`        | 6855420561 | `matador-sevens`         |
| `mau-mau-kitchen`        | Mau-Mau Kitchen: Offline       | `com.streamentry.maumaukitchen`        | 6855405038 | `mau-mau-kitchen`        |
| `maze-nibbler`           | Maze Nibbler: Arcade           | `com.streamentry.mazenibbler`          | 6855427610 | `maze-nibbler`           |
| `meadow-and-den`         | Meadow and Den: Hex Draft      | `com.streamentry.meadowandden`         | 6855421295 | `meadow-and-den`         |
| `mech-grid-eight`        | Mech Grid Eight: Tactics       | `com.streamentry.mechgrideight`        | 6855498059 | `mech-grid-eight`        |
| `micro-realm`            | Micro Realm: Hex Empire        | `com.streamentry.microrealm`           | 6855496349 | `micro-realm`            |
| `midnight-ramen`         | Midnight Ramen: Counter Sim    | `com.streamentry.midnightramen`        | 6855499090 | `midnight-ramen`         |
| `milkweed-garden`        | Milkweed Garden: Butterflies   | `com.streamentry.milkweedgarden`       | 6855367504 | `milkweed-garden`        |
| `mirror-mandala`         | Mirror Mandala: Draw and Calm  | `com.streamentry.mirrormandala`        | 6855366215 | `mirror-mandala`         |
| `montana-gaps`           | Montana Gaps: Solitaire        | `com.streamentry.montanagaps`          | 6855411708 | `montana-gaps`           |
| `morning-gallops`        | Morning Gallops: Stable Sim    | `com.streamentry.morninggallops`       | 6855489974 | `morning-gallops`        |
| `mountain-rescue`        | Mountain Rescue: Helicopter    | `com.streamentry.mountainrescue`       | 6855492914 | `mountain-rescue`        |
| `mud-and-winch`          | Mud and Winch: Off Road        | `com.streamentry.mudandwinch`          | 6855494535 | `mud-and-winch`          |
| `mushroom-patrol`        | Mushroom Patrol: Arcade        | `com.streamentry.mushroompatrol`       | 6855428241 | `mushroom-patrol`        |
| `neon-mortar`            | Neon Mortar: Brick Breaker     | `com.streamentry.neonmortar`           | 6855426190 | `neon-mortar`            |
| `next-pattern`           | Next Pattern: Matrix Puzzles   | `com.streamentry.nextpattern`          | 6855363097 | `next-pattern`           |
| `next-stop`              | Next Stop: Subway Driver       | `com.streamentry.nextstop`             | 6855491993 | `next-stop`              |
| `nine-ball-runout`       | Nine Ball Runout: Pool         | `com.streamentry.nineballrunout`       | 6855433953 | `nine-ball-runout`       |
| `nine-box-tactics`       | Nine Box Tactics: Sudoku Duel  | `com.streamentry.nineboxtactics`       | 6855495375 | `nine-box-tactics`       |
| `nine-rooms`             | Nine Rooms: Small Hotel        | `com.streamentry.ninerooms`            | 6855500174 | `nine-rooms`             |
| `numbrix-trail`          | Stepping Numbers: Path Logic   | `com.streamentry.numbrixtrail`         | 6855406781 | `numbrix-trail`          |
| `nut-and-bolt-sort`      | Nut and Bolt Sort: Calm        | `com.streamentry.nutandboltsort`       | 6855364856 | `nut-and-bolt-sort`      |
| `oche-darts`             | Oche Darts: 501 and Cricket    | `com.streamentry.ochedarts`            | 6855360196 | `oche-darts`             |
| `oh-hell-parlor`         | Oh Hell Parlor: Exact Bid      | `com.streamentry.ohhellparlor`         | 6855404312 | `oh-hell-parlor`         |
| `okey-101-table`         | Okey 101 Table: Offline        | `com.streamentry.okey101table`         | 6855361898 | `okey-101-table`         |
| `one-long-fairway`       | One Long Fairway: Desert Golf  | `com.streamentry.onelongfairway`       | 6855434755 | `one-long-fairway`       |
| `orb-cascade`            | Orb Cascade: Chain Reaction    | `com.streamentry.orbcascade`           | 6855366212 | `orb-cascade`            |
| `pacenote`               | Pacenote: Top Down Rally       | `com.streamentry.pacenote`             | 6855494263 | `pacenote`               |
| `pack-light`             | Pack Light: Bag Builder        | `com.streamentry.packlight`            | 6855495556 | `pack-light`             |
| `paddle-court`           | Paddle Court: Arcade Rally     | `com.streamentry.paddlecourt`          | 6855431256 | `paddle-court`           |
| `paired-boulevard`       | Paired Boulevard: Solitaire    | `com.streamentry.pairedboulevard`      | 6855411306 | `paired-boulevard`       |
| `palindrome-forge`       | Palindrome Forge: Word Puzzle  | `com.streamentry.palindromeforge`      | 6855361829 | `palindrome-forge`       |
| `pallet-shift`           | Pallet Shift: Forklift         | `com.streamentry.palletshift`          | 6855492019 | `pallet-shift`           |
| `pantry-triples`         | Pantry Triples: Shelf Match    | `com.streamentry.pantrytriples`        | 6855365227 | `pantry-triples`         |
| `paper-football-flick`   | Paper Football Flick           | `com.streamentry.paperfootballflick`   | 6855439207 | `paper-football-flick`   |
| `paper-glider`           | Paper Glider: Fold and Fly     | `com.streamentry.paperglider`          | 6855506213 | `paper-glider`           |
| `parcel-loop`            | Parcel Loop: Route Puzzle      | `com.streamentry.parcelloop`           | 6855366878 | `parcel-loop`            |
| `parlor-charades`        | Parlor Charades: Offline       | `com.streamentry.parlorcharades`       | 6855362571 | `parlor-charades`        |
| `pass-the-quiz`          | Pass the Quiz: Party Trivia    | `com.streamentry.passthequiz`          | 6855362496 | `pass-the-quiz`          |
| `patchwork-duel`         | Patchwork Duel: Quilt Tiles    | `com.streamentry.patchworkduel`        | 6855422701 | `patchwork-duel`         |
| `patience-dungeon`       | Patience Dungeon: Card Crawl   | `com.streamentry.patiencedungeon`      | 6855497795 | `patience-dungeon`       |
| `patio-mosaic`           | Patio Mosaic: Tile Art         | `com.streamentry.patiomosaic`          | 6855365145 | `patio-mosaic`           |
| `pearl-lacework`         | Pearl Lacework: Masyu Loops    | `com.streamentry.pearllacework`        | 6855406308 | `pearl-lacework`         |
| `peg-rain`               | Peg Rain: Drop Puzzle          | `com.streamentry.pegrain`              | 6855439339 | `peg-rain`               |
| `pin-the-capital`        | Pin the Capital: Map Quiz      | `com.streamentry.pinthecapital`        | 6855360302 | `pin-the-capital`        |
| `pine-chains`            | Pine Chains: Disc Golf         | `com.streamentry.pinechains`           | 6855437598 | `pine-chains`            |
| `pit-wall`               | Box This Lap: Race Strategy    | `com.streamentry.pitwall`              | 6855440822 | `pit-wall`               |
| `pixel-bench`            | Pixel Bench: Sprite Studio     | `com.streamentry.pixelbench`           | 6855503363 | `pixel-bench`            |
| `pocket-conveyor`        | Pocket Conveyor: Factory Grid  | `com.streamentry.pocketconveyor`       | 6855366874 | `pocket-conveyor`        |
| `pocket-midway`          | Pocket Midway: Theme Park      | `com.streamentry.pocketmidway`         | 6855501162 | `pocket-midway`          |
| `pocket-putt`            | Pocket Putt: Offline Mini Golf | `com.streamentry.pocketputt`           | 6855361282 | `pocket-putt`            |
| `poker-lattice`          | Poker Lattice: Solitaire       | `com.streamentry.pokerlattice`         | 6855411020 | `poker-lattice`          |
| `polar-camp`             | Polar Camp: Expedition         | `com.streamentry.polarcamp`            | 6855496680 | `polar-camp`             |
| `portrait-dungeon`       | Portrait Dungeon: One Hand     | `com.streamentry.portraitdungeon`      | 6855497325 | `portrait-dungeon`       |
| `postcard-pages`         | Postcard Pages: Scrapbook      | `com.streamentry.postcardpages`        | 6855505482 | `postcard-pages`         |
| `powder-run`             | Powder Run: Snowboarding       | `com.streamentry.powderrun`            | 6855491005 | `powder-run`             |
| `president-table`        | President Table: Daifugo       | `com.streamentry.presidenttable`       | 6855363944 | `president-table`        |
| `pulley-and-weight`      | Pulley and Weight: Lift Logic  | `com.streamentry.pulleyandweight`      | 6855364268 | `pulley-and-weight`      |
| `quiet-depth`            | Quiet Depth: Sonar Hunt        | `com.streamentry.quietdepth`           | 6855494972 | `quiet-depth`            |
| `quiet-hide`             | Quiet Hide: Birdwatching       | `com.streamentry.quiethide`            | 6855366218 | `quiet-hide`             |
| `rails-on-paper`         | Rails on Paper: Roll and Write | `com.streamentry.railsonpaper`         | 6855417632 | `rails-on-paper`         |
| `raked-sand`             | Raked Sand: Zen Garden         | `com.streamentry.rakedsand`            | 6855366793 | `raked-sand`             |
| `ramp-lines`             | Ramp Lines: Skateboarding      | `com.streamentry.ramplines`            | 6855490675 | `ramp-lines`             |
| `red-soil`               | Red Soil: Mars Terraforming    | `com.streamentry.redsoil`              | 6855502650 | `red-soil`               |
| `reel-times`             | Reel Times: Cinema Schedule    | `com.streamentry.reeltimes`            | 6855500190 | `reel-times`             |
| `regex-crossword-lab`    | Regex Crossword Lab            | `com.streamentry.regexcrosswordlab`    | 6855363133 | `regex-crossword-lab`    |
| `ribbon-loops`           | Ribbon Loops: Hex Tiles        | `com.streamentry.ribbonloops`          | 6855422450 | `ribbon-loops`           |
| `road-trip-bingo`        | Road Trip Bingo: Car Spotting  | `com.streamentry.roadtripbingo`        | 6855362205 | `road-trip-bingo`        |
| `roastery-row`           | Roastery Row: Coffee Sim       | `com.streamentry.roasteryrow`          | 6855498741 | `roastery-row`           |
| `rod-and-goal`           | Rod and Goal: Foosball         | `com.streamentry.rodandgoal`           | 6855436247 | `rod-and-goal`           |
| `roman-numeral-forge`    | Roman Numeral Forge            | `com.streamentry.romannumeralforge`    | 6855510092 | `roman-numeral-forge`    |
| `root-words-match`       | Root Words: Latin and Greek    | `com.streamentry.rootwordsmatch`       | 6855362027 | `root-words-match`       |
| `rope-untie`             | Rope Untie: Tangle Puzzle      | `com.streamentry.ropeuntie`            | 6855364545 | `rope-untie`             |
| `rotation-six`           | Rotation Six: Volleyball       | `com.streamentry.rotationsix`          | 6855443172 | `rotation-six`           |
| `row-by-row`             | Row by Row: Pixel Waves        | `com.streamentry.rowbyrow`             | 6855426868 | `row-by-row`             |
| `rubber-bridge-table`    | Rubber Bridge Table: Offline   | `com.streamentry.rubberbridgetable`    | 6855359448 | `rubber-bridge-table`    |
| `salvage-yard`           | Salvage Yard: Sorting Sim      | `com.streamentry.salvageyard`          | 6855501430 | `salvage-yard`           |
| `samovar-patience`       | Samovar Patience: Solitaire    | `com.streamentry.samovarpatience`      | 6855412216 | `samovar-patience`       |
| `scopa-courtyard`        | Scopa Courtyard: Offline       | `com.streamentry.scopacourtyard`       | 6855406321 | `scopa-courtyard`        |
| `scorpion-dunes`         | Scorpion Dunes: Solitaire      | `com.streamentry.scorpiondunes`        | 6855409700 | `scorpion-dunes`         |
| `scrum-coach`            | Scrum Coach: Rugby Tactics     | `com.streamentry.scrumcoach`           | 6855442717 | `scrum-coach`            |
| `seatower-bay`           | Seatower Bay: Solitaire        | `com.streamentry.seatowerbay`          | 6855411978 | `seatower-bay`           |
| `second-shelf`           | Second Shelf: Used Bookstore   | `com.streamentry.secondshelf`          | 6855499674 | `second-shelf`           |
| `senet-reeds`            | Senet Reeds: Ancient Race      | `com.streamentry.senetreeds`           | 6855365401 | `senet-reeds`            |
| `setback-saloon`         | Setback Saloon: Pitch Cards    | `com.streamentry.setbacksaloon`        | 6855404465 | `setback-saloon`         |
| `seven-petals`           | Seven Petals: Spelling         | `com.streamentry.sevenpetals`          | 6855424769 | `seven-petals`           |
| `shape-and-hue`          | Shape and Hue: Line Builder    | `com.streamentry.shapeandhue`          | 6855421911 | `shape-and-hue`          |
| `sheepshead-table`       | Sheepshead Table: Offline      | `com.streamentry.sheepsheadtable`      | 6855363898 | `sheepshead-table`       |
| `short-entry-drill`      | Short Entry: Crossword Drill   | `com.streamentry.shortentrydrill`      | 6855362501 | `short-entry-drill`      |
| `six-dice-veranda`       | Six Dice Veranda: Maxi Yatzy   | `com.streamentry.sixdiceveranda`       | 6855414488 | `six-dice-veranda`       |
| `six-guess-post`         | Six Guess Post: Word Guess     | `com.streamentry.sixguesspost`         | 6855425979 | `six-guess-post`         |
| `six-legged-siege`       | Six Legged Siege: Insect Hex   | `com.streamentry.sixleggedsiege`       | 6855415046 | `six-legged-siege`       |
| `sixteen-letters`        | Sixteen Letters: Word Hunt     | `com.streamentry.sixteenletters`       | 6855423911 | `sixteen-letters`        |
| `skat-corner`            | Skat Corner: Offline           | `com.streamentry.skatcorner`           | 6855405755 | `skat-corner`            |
| `skyshield`              | Skyshield: Defend the City     | `com.streamentry.skyshield`            | 6855428610 | `skyshield`              |
| `sleeper-carriage`       | Sleeper Carriage: Mystery      | `com.streamentry.sleepercarriage`      | 6855506762 | `sleeper-carriage`       |
| `slice-the-field`        | Slice the Field: Territory     | `com.streamentry.slicethefield`        | 6855431806 | `slice-the-field`        |
| `snowglobe-shop`         | Snowglobe Shop: Builder        | `com.streamentry.snowglobeshop`        | 6855505822 | `snowglobe-shop`         |
| `sourdough-dawn`         | Sourdough Dawn: Bakery Sim     | `com.streamentry.sourdoughdawn`        | 6855498830 | `sourdough-dawn`         |
| `spelling-bound`         | Spelling Bound: Word Roguelike | `com.streamentry.spellingbound`        | 6855495633 | `spelling-bound`         |
| `spit-and-speed`         | Spit and Speed: Reflex Cards   | `com.streamentry.spitandspeed`         | 6855405511 | `spit-and-speed`         |
| `splashdown`             | Splashdown: Reentry            | `com.streamentry.splashdown`           | 6855494846 | `splashdown`             |
| `springs-and-hills`      | Springs and Hills: Climb       | `com.streamentry.springsandhills`      | 6855494182 | `springs-and-hills`      |
| `stacked-letters`        | Stacked Letters: 3D Words      | `com.streamentry.stackedletters`       | 6855425423 | `stacked-letters`        |
| `star-squadron-on-paper` | Star Squadron on Paper: Dice   | `com.streamentry.starsquadrononpaper`  | 6855418315 | `star-squadron-on-paper` |
| `still-arrow`            | Still Arrow: Wind Archery      | `com.streamentry.stillarrow`           | 6855437265 | `still-arrow`            |
| `stuck-elevator`         | Stuck Elevator: Tiny Escapes   | `com.streamentry.stuckelevator`        | 6855509171 | `stuck-elevator`         |
| `sueca-table`            | Sueca Table: Offline Cards     | `com.streamentry.suecatable`           | 6855363039 | `sueca-table`            |
| `sumo-stable`            | Sumo Stable: Training Sim      | `com.streamentry.sumostable`           | 6855491393 | `sumo-stable`            |
| `surakarta-loops`        | Surakarta Loops: Board Game    | `com.streamentry.surakartaloops`       | 6855365459 | `surakarta-loops`        |
| `sushi-belt`             | Sushi Belt: Conveyor Sim       | `com.streamentry.sushibelt`            | 6855499438 | `sushi-belt`             |
| `syllable-tiles`         | Syllable Tiles: Word Clues     | `com.streamentry.syllabletiles`        | 6855361827 | `syllable-tiles`         |
| `tabletop-railway`       | Tabletop Railway: Model Train  | `com.streamentry.tabletoprailway`      | 6855368260 | `tabletop-railway`       |
| `ten-by-ten-draughts`    | Ten by Ten Draughts: Offline   | `com.streamentry.tenbytendraughts`     | 6855413803 | `ten-by-ten-draughts`    |
| `ten-events`             | Ten Events: Decathlon          | `com.streamentry.tenevents`            | 6855490356 | `ten-events`             |
| `ten-minute-loop`        | Ten Minute Loop: Story         | `com.streamentry.tenminuteloop`        | 6855508151 | `ten-minute-loop`        |
| `ten-pin-hook`           | Ten Pin Hook: Bowling          | `com.streamentry.tenpinhook`           | 6855361122 | `ten-pin-hook`           |
| `three-corner-tiles`     | Three Corner Tiles             | `com.streamentry.threecornertiles`     | 6855422124 | `three-corner-tiles`     |
| `three-rail-carom`       | Three Rail Carom: Billiards    | `com.streamentry.threerailcarom`       | 6855434095 | `three-rail-carom`       |
| `three-story-climb`      | Three Story Climb: Towers      | `com.streamentry.threestoryclimb`      | 6855413029 | `three-story-climb`      |
| `tide-pool`              | Tide Pool: Shell Collecting    | `com.streamentry.tidepool`             | 6855503882 | `tide-pool`              |
| `tigers-and-goats`       | Tigers and Goats: Bagh-Chal    | `com.streamentry.tigersandgoats`       | 6855364886 | `tigers-and-goats`       |
| `timber-toss`            | Timber Toss: Slingshot         | `com.streamentry.timbertoss`           | 6855433185 | `timber-toss`            |
| `topple-line`            | Topple Line: Domino Puzzle     | `com.streamentry.toppleline`           | 6855364266 | `topple-line`            |
| `train-station-dominoes` | Train Station Dominoes         | `com.streamentry.trainstationdominoes` | 6855420905 | `train-station-dominoes` |
| `transit-lines`          | Transit Lines: Metro Map Quiz  | `com.streamentry.transitlines`         | 6855509352 | `transit-lines`          |
| `treasure-strata`        | Treasure Strata: Solitaire     | `com.streamentry.treasurestrata`       | 6855410771 | `treasure-strata`        |
| `trench-and-bucket`      | Trench and Bucket: Excavator   | `com.streamentry.trenchandbucket`      | 6855493943 | `trench-and-bucket`      |
| `tressette-table`        | Tressette Table: Offline       | `com.streamentry.tressettetable`       | 6855363834 | `tressette-table`        |
| `truco-patio`            | Truco Patio: Offline Cards     | `com.streamentry.trucopatio`           | 6855360986 | `truco-patio`            |
| `truss-and-span`         | Truss and Span: Bridge Build   | `com.streamentry.trussandspan`         | 6855366144 | `truss-and-span`         |
| `tube-pour`              | Tube Pour: Calm Color Sort     | `com.streamentry.tubepour`             | 6855360984 | `tube-pour`              |
| `tug-and-tow`            | Tug and Tow: Channel Escort    | `com.streamentry.tugandtow`            | 6855492765 | `tug-and-tow`            |
| `tunnel-badger`          | Tunnel Badger: Dig Arcade      | `com.streamentry.tunnelbadger`         | 6855432125 | `tunnel-badger`          |
| `tute-table`             | Tute Table: Spanish Cards      | `com.streamentry.tutetable`            | 6855363208 | `tute-table`             |
| `twin-stick-cellar`      | Twin Stick Cellar: Arcade      | `com.streamentry.twinstickcellar`      | 6855430686 | `twin-stick-cellar`      |
| `two-tongue-match`       | Two Tongue Match: Word Pairs   | `com.streamentry.twotonguematch`       | 6855362382 | `two-tongue-match`       |
| `ur-rosette`             | Ur Rosette: Ancient Race       | `com.streamentry.urrosette`            | 6855364186 | `ur-rosette`             |
| `vector-drift`           | Vector Drift: Space Rocks      | `com.streamentry.vectordrift`          | 6855426620 | `vector-drift`           |
| `verse-and-meter`        | Verse and Meter: Rhyme Puzzle  | `com.streamentry.verseandmeter`        | 6855361781 | `verse-and-meter`        |
| `vine-and-vintage`       | Vine and Vintage: Winery       | `com.streamentry.vineandvintage`       | 6855501354 | `vine-and-vintage`       |
| `wash-and-play`          | Wash and Play: Laundromat      | `com.streamentry.washandplay`          | 6855499910 | `wash-and-play`          |
| `wastebasket`            | Wastebasket: Paper Toss        | `com.streamentry.wastebasket`          | 6855435965 | `wastebasket`            |
| `wax-and-wick`           | Wax and Wick: Candle Maker     | `com.streamentry.waxandwick`           | 6855504778 | `wax-and-wick`           |
| `wheel-and-glaze`        | Wheel and Glaze: Pottery       | `com.streamentry.wheelandglaze`        | 6855366795 | `wheel-and-glaze`        |
| `winding-path`           | Winding Path: Tile Survival    | `com.streamentry.windingpath`          | 6855422567 | `winding-path`           |
| `windowsill-bonsai`      | Windowsill Bonsai: Terrarium   | `com.streamentry.windowsillbonsai`     | 6855366002 | `windowsill-bonsai`      |
| `windward`               | Windward: Sailing Regatta      | `com.streamentry.windward`             | 6855491121 | `windward`               |
| `word-golf-links`        | Word Golf Links: Par Words     | `com.streamentry.wordgolflinks`        | 6855425731 | `word-golf-links`        |
| `wrap-rows`              | Wrap Rows: Sliding Puzzle      | `com.streamentry.wraprows`             | 6855364836 | `wrap-rows`              |
| `yukon-cabin`            | Yukon Cabin: Solitaire         | `com.streamentry.yukoncabin`           | 6855408281 | `yukon-cabin`            |

## No record yet

Every game with a registered bundle ID had a record on 2027-01-02, except `com.streamentry.schnapsencafe`. That ID is registered but
unused: Chalk Sixty-Six is the Schnapsen game.

## Notes

- **Twin Target** also had a note to clear the title and pass the play test before a record is created. Its placeholder was made
  on 2027-01-01 before that note was seen. The note still blocks any build upload or submission.
- `domino-quilt`, `marble-fork`, `matchstick-post`, `phrasebridge`, `phraseframe`, `stickwright`, `tile-relay` and
  `twin-target` are research games without export presets. When one gets presets, use the bundle ID above.
- **Right of Way, Spark & Ore and Twin Frames:** the owner approved creating their placeholders on 2027-01-02. The titles are not
  trademark-cleared, and the holds in `store/release-status.csv` still block any build upload or submission. "Right of Way" alone is in
  use by another developer, so the record carries a longer name than `docs/store/en-US.json`.
- "Pocket Atlas" and "Rain Garden" are in use by other developers, so those records carry a longer name than `docs/store/en-US.json`.
  Change the store text before the first submission. The names of the four merge prototypes are longer too.
- **Overlaps:** the placeholder `cassino-table` is the same game as Kitchen Cassino, and `short-entry-drill` is the same idea (IR-273) as
  Erne Spotter. Do not submit both of a pair; reuse or leave those two placeholders.
