extends RefCounted
## Guest roster and the three-night schedule. Dialogue lives in guests_night1.gd,
## guests_night2.gd and guests_night3.gd; rules live in guest_rules.gd.
##
## Each night is a fixed list of visits (a guest may return on a later night).
## Every guest has a conversation graph with an "open" node, optional opener variants
## for returning guests (keyed by how their last visit ended), and three endings:
## "reveal" (the worry comes out), "storm" (walked out) and "leave" (ran out of beats).

const N1 = preload("res://scripts/guests_night1.gd")
const N2 = preload("res://scripts/guests_night2.gd")
const N3 = preload("res://scripts/guests_night3.gd")

const NIGHTS: Array = [
	["tomas", "nell", "pip", "marek", "corin", "harlan"],
	["ines", "dev", "ama", "joss", "corin", "bea"],
	["harlan", "bea", "felix", "rosa", "teodor", "iris"],
]
const NIGHT_TITLES: Array = ["Night one: the easy hour", "Night two: strangers", "Night three: the regulars"]
const GROUP_NAMES: Array = ["friend", "stranger", "regular"]
const TEA_NOTES: Array = [
	"You pour a cup for them without a word. Steam rises between you.",
	"The pot goes back on the stove. Nobody is rushing tonight.",
	"A quiet beat passes. The lantern flickers and settles.",
	"You top up the cup and leave the spoon where it is.",
]

static var GUESTS: Dictionary = _merge()


static func _merge() -> Dictionary:
	var out: Dictionary = {}
	out.merge(N1.build())
	out.merge(N2.build())
	out.merge(N3.build())
	return out


static func unique_ids() -> Array:
	var seen: Array = []
	for night in NIGHTS:
		for guest_id in night:
			if not seen.has(guest_id):
				seen.append(guest_id)
	return seen


static func night_count() -> int:
	return NIGHTS.size()


static func visits_for(guest_id: String) -> int:
	var count: int = 0
	for night in NIGHTS:
		count += night.count(guest_id)
	return count
