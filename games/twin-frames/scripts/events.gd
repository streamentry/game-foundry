extends RefCounted
## Pure event sentences for Twin Frames: leader line, calm event text and
## small lookups over the state. Static functions only; never mutates input.

const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")


## "A leads, 23 to 19." / "B leads, 21 to 19." / "Tied at 12. A wins ties."
static func leader_line(state: Dictionary) -> String:
    var sums: Array = _sums(state)
    var a_sum: int = int(sums[0])
    var b_sum: int = int(sums[1])
    if a_sum > b_sum:
        return "A leads, %d to %d." % [a_sum, b_sum]
    if b_sum > a_sum:
        return "B leads, %d to %d." % [b_sum, a_sum]
    return "Tied at %d. A wins ties." % a_sum


## One calm sentence about what just happened, or "" for a plain move.
## Priority: first tier, new best score, leader change, exposed tier, nothing.
static func describe(before: Dictionary, after: Dictionary, action: String, best_before: int) -> String:
    if action == "expose" and top_tier(after) > top_tier(before):
        return "First %s this game." % Palette.TIER_NAMES[top_tier(after)]

    var score_before: int = int(before["score"])
    var score_after: int = int(after["score"])
    if score_after > best_before and best_before > 0 and score_before <= best_before:
        return "New best score: %d." % score_after

    var lead_before: String = _leader(before)
    var lead_after: String = _leader(after)
    if lead_before != lead_after:
        var sums: Array = _sums(after)
        if lead_after == "tie":
            return "The frames are tied at %d." % int(sums[0])
        var lead_sum: int = int(sums[0]) if lead_after == "A" else int(sums[1])
        var other_sum: int = int(sums[1]) if lead_after == "A" else int(sums[0])
        return "Frame %s now leads, %d to %d." % [lead_after, lead_sum, other_sum]

    if action == "expose":
        var cell: int = exposed_cell(before, after)
        if cell >= 0:
            var frame: String = "A" if int(after["a"][cell]) > int(before["a"][cell]) else "B"
            var tier: int = int(after["a"][cell]) if frame == "A" else int(after["b"][cell])
            return "Exposed a %s. Frame %s climbed." % [Palette.TIER_NAMES[tier], frame]
    return ""


## Highest tier present on either frame; 0 when both frames are empty.
static func top_tier(state: Dictionary) -> int:
    var best: int = 0
    for frame in ["a", "b"]:
        for tier in state[frame]:
            best = maxi(best, int(tier))
    return best


## Index of the first cell where a tier increased on either frame, or -1.
static func exposed_cell(before: Dictionary, after: Dictionary) -> int:
    for cell in range(Rules.CELLS):
        if int(after["a"][cell]) > int(before["a"][cell]):
            return cell
        if int(after["b"][cell]) > int(before["b"][cell]):
            return cell
    return -1


static func _sums(state: Dictionary) -> Array:
    return [Rules.sum_tiers(state["a"]), Rules.sum_tiers(state["b"])]


## "A" or "B" for the frame ahead on tier sum, "tie" when equal.
static func _leader(state: Dictionary) -> String:
    var sums: Array = _sums(state)
    if int(sums[0]) > int(sums[1]):
        return "A"
    if int(sums[1]) > int(sums[0]):
        return "B"
    return "tie"


## Title for one frame: its tier total, and "stronger" on the frame that would
## climb on the next expose (ties go to A). Example: "FRAME A    total 23    stronger".
static func frame_title(state: Dictionary, frame: int) -> String:
    var sum_a: int = Rules.sum_tiers(state["a"])
    var sum_b: int = Rules.sum_tiers(state["b"])
    var total: int = sum_a if frame == 0 else sum_b
    var stronger: bool = (sum_a >= sum_b) if frame == 0 else (sum_b > sum_a)
    var letter: String = "A" if frame == 0 else "B"
    return "FRAME %s    total %d%s" % [letter, total, "    stronger" if stronger else ""]
