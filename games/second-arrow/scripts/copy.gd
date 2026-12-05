extends RefCounted
## Every player-facing explanation. HOW_TO_PLAY and the hints must never contain a
## phrase from HIDDEN_RULE_WORDS (test_scene.gd checks this, case-insensitively).
## Controls are explained; the consequences of a choice are left to play.

const TITLE: String = "The Second Arrow"
const CALM_LINE: String = "Some things just happen. What you add afterwards is up to you."
const RULE_LINE: String = "First Arrows always land. Tap a Second Arrow, or press DISSOLVE NEAREST, before it reaches the centre."
const RESEARCH_NOTE: String = "Research prototype. Not validated with adults aged 40+."

const HOW_TO_PLAY: String = "How to play\n" \
	+ "- ABSORB or DODGE the First Arrow during its countdown, or do neither.\n" \
	+ "- Tap a Second Arrow, or press DISSOLVE NEAREST, before it reaches the centre.\n" \
	+ "- Start runs the clock. Pause stops it."

const HIDDEN_RULE_WORDS: PackedStringArray = [
	"dodging makes", "dodge makes", "dodge spawns", "dodging spawns", "dodge brings", "dodging brings",
	"absorb is", "absorbing is", "don't dodge", "do not dodge", "accept the",
	"makes things worse", "makes it worse", "better than dodg", "instead of dodg",
]

## Win tier lines (Rules.win_tier 1 to 3). They describe the run only: no score,
## no streak, no rank, no health or cognitive claim.
const TIER_STILL: String = "Still: the ridge is quiet again."
const TIER_SETTLED: String = "Settled: the ridge came to rest, and you kept a fair share of your steadiness."
const TIER_STEADY: String = "Steady: you kept most of your steadiness."


## The line for a win tier from Rules.win_tier: "" for tier 0 (not won).
static func tier_line(tier: int) -> String:
	match tier:
		3:
			return TIER_STEADY
		2:
			return TIER_SETTLED
		1:
			return TIER_STILL
		_:
			return ""


const HINT_QUESTION: String ="Hint: What happened right after you dodged?"
const HINT_PLAIN: String = "Hint: Count the Second Arrows after an absorb, then after a dodge. Compare the two."


## Hint text for a hint tier from Rules.hint_tier: "" for tier 0.
static func hint_for_tier(tier: int) -> String:
	if tier >= 2:
		return HINT_PLAIN
	if tier == 1:
		return HINT_QUESTION
	return ""
