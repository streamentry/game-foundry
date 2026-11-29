extends RefCounted
## Text scale for the Larger text option. Pure: no UI, no file access.
const LARGER_SCALE: float = 1.2
const MIN_TEXT_PX: int = 16

static func scaled_size(base: int, larger: bool) -> int:
    var size: float = float(base) * (LARGER_SCALE if larger else 1.0)
    return maxi(MIN_TEXT_PX, int(roundf(size)))
