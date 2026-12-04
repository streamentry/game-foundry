extends RefCounted
## Made by Hand: pure helpers for the gallery line. The gallery remembers the
## highest real tier ever made on this device, so the line under the forecast
## never shrinks when a board is cleared or a run restarts. Static functions only.

const Rules = preload("res://scripts/rules.gd")
const Moments = preload("res://scripts/moments.gd")


## The gallery line for the highest tier made. Tiers outside 1..7 are clamped.
static func line(tier: int) -> String:
	var top: int = clampi(tier, 1, Rules.MAX_REAL_TIER)
	if top < Rules.MAX_REAL_TIER:
		return "Gallery: %d of 7 made. Next to make: %s." % [top, Rules.real_name(top + 1)]
	return "Gallery: all 7 made, Masterpiece included."


## The gallery tier after a move: the best seen so far, or the board's highest
## real tile if that is higher. Slop, Bait and Bloat never count. Never lowers.
static func raised(best: int, board: Array) -> int:
	return clampi(maxi(best, Moments.max_real_tier(board)), 1, Rules.MAX_REAL_TIER)


## The status sentence for a tier that just entered the gallery.
static func new_entry_line(tier: int) -> String:
	return "New in your gallery: %s." % Rules.real_name(tier)
