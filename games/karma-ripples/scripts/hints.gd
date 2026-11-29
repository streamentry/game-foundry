extends RefCounted
## Hint rules for Ripples (MM-007). A hint appears only after repeated unsolved runs
## of the same scene; the first hint is a question, the later one is plainer.

const Copy = preload("res://scripts/copy.gd")

const HINT_AFTER: int = 3
const PLAINER_AFTER: int = 6


## Empty string until HINT_AFTER unsolved runs. Then the question hint, and after
## PLAINER_AFTER unsolved runs the plainer one.
static func hint_for(unsolved_runs: int) -> String:
	if unsolved_runs < HINT_AFTER:
		return ""
	if unsolved_runs < PLAINER_AFTER:
		return Copy.HINT_FIRST
	return Copy.HINT_PLAIN
