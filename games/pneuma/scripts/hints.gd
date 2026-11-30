extends RefCounted
## Hint ladder. Nothing shows until a course has been lost FIRST_HINT_FAILS
## times; the first hint is a question, and after PLAIN_HINT_FAILS losses it
## becomes plainer. Pure: the caller supplies the loss count.

const FIRST_HINT_FAILS: int = 2
const PLAIN_HINT_FAILS: int = 4
const STAGE_NONE: int = 0
const STAGE_QUESTION: int = 1
const STAGE_PLAIN: int = 2


static func stage(fails: int) -> int:
	if fails >= PLAIN_HINT_FAILS:
		return STAGE_PLAIN
	if fails >= FIRST_HINT_FAILS:
		return STAGE_QUESTION
	return STAGE_NONE
