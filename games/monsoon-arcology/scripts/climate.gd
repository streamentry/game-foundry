extends RefCounted
## Pure season schedule for Monsoon Arcology. No Node access.
## A season is a string id. Seasons advance every SEASON_LENGTH changing moves.

const TEMPERATE: String = "temperate"
const HEATWAVE: String = "heatwave"
const MONSOON: String = "monsoon"
const SOLAR: String = "solar"

const SEASONS: Array = ["temperate", "heatwave", "monsoon", "solar"]
const SEASON_LENGTH: int = 15

const NAMES: Dictionary = {
	"temperate": "Temperate",
	"heatwave": "Heatwave",
	"monsoon": "Monsoon",
	"solar": "Solar Bloom",
}

const RULES: Dictionary = {
	"temperate": "Standard merges. Seeds grow and Water joins Water.",
	"heatwave": "Top row wilts unless touching Water.",
	"monsoon": "Down swipes mudslide: Seeds under tall plants crush.",
	"solar": "Merges jump two growth stages.",
}

## Spawn thresholds as cumulative percentages: [seed_below, sprout_below].
## Anything at or above sprout_below is Water.
const SPAWN_SEED_BELOW: Dictionary = {"temperate": 80, "heatwave": 80, "monsoon": 70, "solar": 80}
const SPAWN_SPROUT_BELOW: Dictionary = {"temperate": 90, "heatwave": 90, "monsoon": 80, "solar": 90}


## Season in force for a move made when `moves` changing moves have already happened.
@warning_ignore("integer_division")
static func season_at(moves: int) -> String:
	var index: int = (maxi(moves, 0) / SEASON_LENGTH) % SEASONS.size()
	return SEASONS[index]


static func season_name(season: String) -> String:
	return str(NAMES.get(season, "Unknown"))


static func rule_line(season: String) -> String:
	return str(RULES.get(season, ""))


## Next season and how many changing moves until it begins.
static func forecast(moves: int) -> Dictionary:
	var safe_moves: int = maxi(moves, 0)
	var current: String = season_at(safe_moves)
	var next_index: int = (SEASONS.find(current) + 1) % SEASONS.size()
	var remaining: int = SEASON_LENGTH - (safe_moves % SEASON_LENGTH)
	return {
		"next": SEASONS[next_index],
		"name": season_name(SEASONS[next_index]),
		"moves_until": remaining,
	}


## Maps a roll 0..99 to a spawn kind: "seed", "sprout" or "water".
static func spawn_kind(season: String, roll: int) -> String:
	if roll < int(SPAWN_SEED_BELOW.get(season, 80)):
		return "seed"
	if roll < int(SPAWN_SPROUT_BELOW.get(season, 90)):
		return "sprout"
	return "water"


static func is_valid_season(season: String) -> bool:
	return SEASONS.has(season)
