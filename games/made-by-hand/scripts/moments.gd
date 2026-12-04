extends RefCounted
## Made by Hand: pure helpers for the merge moment. A tier that first appears on
## the board gets one frame and one status sentence until the next move. Static
## functions only, no Node access, so the rules are testable without a scene.

const Rules = preload("res://scripts/rules.gd")


## Highest tier among real tiles on the board, 0 when there are none.
static func max_real_tier(board: Array) -> int:
	var top: int = 0
	for tile in board:
		if tile != null and tile["kind"] == "real":
			top = maxi(top, int(tile["tier"]))
	return top


## The new tier when the board reaches a tier it never had before. Tier 1 never
## counts, so a spawned Sketch is not a moment. Returns 0 when nothing new rose.
static func new_top_tier(before: Array, after: Array) -> int:
	var now: int = max_real_tier(after)
	if now > max_real_tier(before) and now > 1:
		return now
	return 0


## Sorted, unique cell indices of the merge events.
static func merge_cells(events: Array) -> Array:
	var cells: Array = []
	for event in events:
		if event["type"] == "merge" and not cells.has(int(event["cell"])):
			cells.append(int(event["cell"]))
	cells.sort()
	return cells


## The merge cell that made the new tier, or -1. Only a merge is a moment: a
## spawned Zine raises the top tier without a merge and gets no frame or line.
static func frame_cell(after: Array, events: Array, tier: int) -> int:
	for cell in merge_cells(events):
		if _is_real_tier(after[cell], tier):
			return cell
	return -1


static func first_line(tier: int) -> String:
	return "First %s on this board." % Rules.real_name(tier)


static func _is_real_tier(tile: Variant, tier: int) -> bool:
	return tile != null and tile["kind"] == "real" and int(tile["tier"]) == tier
