extends RefCounted
## The hint: the sharp player's move and one thing about it that is certainly true. It never
## says the move is the best one. API: see rules.gd.

const Rules = preload("res://scripts/rules.gd")
const Odds = preload("res://scripts/odds.gd")
const AI = preload("res://scripts/ai.gd")

const OFF := "off"              # it bears the piece off
const CAPTURE := "capture"      # it sends a piece back
const ROSETTE := "rosette"      # it lands on a rosette: another throw
const ESCAPE := "escape"        # the piece is less likely to be hit there: args before, after
const SAFE := "safe"            # the other side's next throw cannot hit it there
const FORWARD := "forward"      # it moves along; nothing else is claimed


static func for_state(state: Dictionary) -> Dictionary:
	return reason_for(state, AI.choose(Rules.view(state), AI.SHARP))


## The reason for one open move; the first of the kinds above that is true of it.
static func reason_for(state: Dictionary, from: int) -> Dictionary:
	var done := Rules.move(state, from)
	if done["error"] != "":
		return {"from": -1, "reason_key": "", "reason_args": {}}
	var to := from + int(state["throw"])
	var captured := false
	for event: Dictionary in done["events"]:
		if event["type"] == "capture":
			captured = true
	var key := FORWARD
	var args := {}
	if to == Rules.OFF:
		key = OFF
	elif captured:
		key = CAPTURE
	elif Rules.is_rosette(to):
		key = ROSETTE
	else:
		var side := int(state["turn"])
		var before := Odds.hit_chance(state, side, from)
		var now := Odds.hit_chance(done["state"], side, to)
		if before > now:
			key = ESCAPE
			args = {"before": before, "after": now}
		elif now == 0:
			key = SAFE
	return {"from": from, "reason_key": key, "reason_args": args}
