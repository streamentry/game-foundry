extends RefCounted
## Pure feel rules for Cutting Room: how far a cut pops on the board, and which
## tiers earn a named moment in the status line. No scene or node is used here.

## Peak scale of a cut's pop: element 0 is tier 1 (Montage) through element 4 for tier 5.
const POP_SCALE: Array = [1.04, 1.05, 1.07, 1.10, 1.12]
## Tiers from this one up get a second status sentence naming the scene.
const BIG_TIER: int = 4


## Peak scale for a cut that made a tile of this tier. Strictly rises with tier.
static func pop_scale(tier: int) -> float:
	return float(POP_SCALE[clampi(tier, 1, 5) - 1])


## True when a tile of this tier deserves the named big-moment sentence.
static func big_moment(tier: int) -> bool:
	return tier >= BIG_TIER
