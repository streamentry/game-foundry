extends RefCounted
## Shared constants for the Stomplands board. Kept in one file so rules.gd,
## giants.gd and the UI agree without preload cycles.

const VERSION: int = 1
const SIZE: int = 5
const CELLS: int = 25
const GIANT_SIZE: int = 2
const EMPTY: int = 0
const HUT: int = 1
const SUBURB: int = 2
const DOWNTOWN: int = 3
const TOWER: int = 4
const SKYSCRAPER: int = 5
const MAX_TIER: int = 5
const RUBBLE: int = 6
## Transient marker used only while a slide resolves. Never stored.
const HATCH: int = 7
const START_POWER: int = 3
const WILD_EVERY: int = 25
const HATCH_SCORE: int = 32
const RUBBLE_VANISH_SCORE: int = 10
const COMBAT_SCORE_PER_POWER: int = 200
const HUT_SPAWN_PERCENT: int = 90
const DIRS: Array = ["up", "down", "left", "right"]
const NAMES: Array = ["", "Hut", "Suburb", "Downtown", "Tower", "Skyscraper", "Rubble"]
const GLYPHS: Array = ["", "^", "=", "#", "|", "*", "×"]


static func is_building(code: int) -> bool:
	return code >= HUT and code <= MAX_TIER


## Points for a building of this tier (the default 2^tier rule).
static func tile_value(tier: int) -> int:
	return 1 << tier


## Short text lines for a cell label. Long names are split so 16 px fits a 5-wide board.
static func label_lines(code: int) -> PackedStringArray:
	if code == SKYSCRAPER:
		return PackedStringArray(["Sky", "scraper"])
	return PackedStringArray([String(NAMES[code])])
