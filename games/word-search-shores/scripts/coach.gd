extends RefCounted
## First-board coach (idea 3): a one-line prompt on journey board 1 that teaches the first
## move by doing. Pure step rules; main.gd decides when to call them and shows the text
## through the status line.
##
## Steps: OFF (nothing shown), FIRST (tap a word's first letter), LAST (tap its last
## letter), FOUND (the first word is found; cleared by the next action).

const OFF := 0
const FIRST := 1
const LAST := 2
const FOUND := 3


## FIRST on journey board 1 for a player who has not finished the coach; OFF otherwise.
static func start(level_index: int, in_daily: bool, done: bool) -> int:
	return FIRST if level_index == 0 and not in_daily and not done else OFF


## One tap. `first_pending` is true when the tap chose a first letter. `found` is true
## when the tap pair found a word. FIRST moves to LAST on a first-letter tap; LAST moves
## back to FIRST when the pair found nothing. A found pair waits for after_found().
static func after_tap(step: int, first_pending: bool, found: bool) -> int:
	if step == FIRST and first_pending:
		return LAST
	if step == LAST and not first_pending and not found:
		return FIRST
	return step


## The first word is found: FIRST or LAST becomes FOUND.
static func after_found(step: int) -> int:
	return FOUND if step == FIRST or step == LAST else step


## Any later action (a tap, hint, undo, restart or board change) ends the FOUND line.
static func after_next_action(step: int) -> int:
	return OFF if step == FOUND else step


static func text(step: int) -> String:
	match step:
		FIRST:
			return TranslationServer.translate("Tap a word's first letter.")
		LAST:
			return TranslationServer.translate("Now tap its last letter.")
		FOUND:
			return TranslationServer.translate("Found! Keep going.")
	return ""


## The first letter's cell of the shortest target word (ties: list order), or -1 when
## there is no such word. `word_ends` holds [start cell, end cell] per word.
static func pulse_cell(words: Array, word_ends: Array) -> int:
	var word := -1
	for i in range(words.size()):
		if word < 0 or str(words[i]).length() < str(words[word]).length():
			word = i
	if word < 0 or word >= word_ends.size():
		return -1
	return int(word_ends[word][0])
