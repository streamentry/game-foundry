## Collection seals: the paper seals earned by how many figures are made. Pure, no nodes.
extends RefCounted

const STEPS := [1, 10, 25, 50, 99]
const NAMES := {1: "First figure", 10: "Ten figures", 25: "Twenty-five figures", 50: "Fifty figures", 99: "Every figure"}


## Every step reached by `count` made figures, ascending.
static func earned(count: int) -> Array:
	var out: Array = []
	for s in STEPS:
		if s <= count:
			out.append(s)
	return out


## The highest step reached by going from `before` to `after` made figures, or 0 when none is crossed.
static func new_seal(before: int, after: int) -> int:
	var best := 0
	for s in STEPS:
		if before < s and s <= after:
			best = s
	return best


## The first step above `count`, or 0 once every seal is earned.
static func next_step(count: int) -> int:
	for s in STEPS:
		if s > count:
			return s
	return 0
