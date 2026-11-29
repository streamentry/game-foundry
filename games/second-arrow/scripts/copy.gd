extends RefCounted
## Every player-facing explanation. HOW_TO_PLAY and the hints must never contain a
## phrase from HIDDEN_RULE_WORDS (test_scene.gd checks this, case-insensitively).
## Controls are explained; the consequences of a choice are left to play.

const TITLE: String = "The Second Arrow"
const CALM_LINE: String = "Some things just happen. What you add afterwards is up to you."
const RULE_LINE: String = "First Arrows always land. Tap a Second Arrow, or press DISSOLVE NEAREST, before it reaches the centre."
const RESEARCH_NOTE: String = "Research prototype. Not validated with adults aged 40+."

const HOW_TO_PLAY: String = "- A First Arrow shows at the top with a countdown. It always lands.\n" \
	+ "- During the countdown you can press ABSORB or DODGE (brace). If you press neither, it still lands.\n" \
	+ "- Second Arrows drift toward the centre. Tap one to clear it, or press DISSOLVE NEAREST to clear the one closest to the centre.\n" \
	+ "- Press Start to run the clock. Press Pause to stop it. Nothing moves while paused.\n" \
	+ "- Steadiness is shown as the arc in the centre and as a number. Clear every wave to finish the stage.\n" \
	+ "- The Menu button restarts the stage, opens the stage list, shows this page again, or opens Settings.\n" \
	+ "- Choose Slow or Normal pace in Settings. Slow moves arrows more gently."

const HIDDEN_RULE_WORDS: PackedStringArray = [
	"dodging makes", "dodge makes", "dodge spawns", "dodging spawns", "dodge brings", "dodging brings",
	"absorb is", "absorbing is", "don't dodge", "do not dodge", "accept the",
	"makes things worse", "makes it worse", "better than dodg", "instead of dodg",
]

const HINT_QUESTION: String = "Hint: What happened right after you dodged?"
const HINT_PLAIN: String = "Hint: Count the Second Arrows after an absorb, then after a dodge. Compare the two."


## Hint text for a hint tier from Rules.hint_tier: "" for tier 0.
static func hint_for_tier(tier: int) -> String:
	if tier >= 2:
		return HINT_PLAIN
	if tier == 1:
		return HINT_QUESTION
	return ""
