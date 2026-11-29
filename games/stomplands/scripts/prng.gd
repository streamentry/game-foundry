extends RefCounted
## Deterministic 32-bit xorshift. The generator state is a plain int stored in
## the board dictionary as "rng", so undo (which restores whole states) also
## restores the random sequence.

const MASK: int = 0xFFFFFFFF
const FALLBACK_SEED: int = 2463534242


static func seed_value(seed_in: int) -> int:
	var s: int = seed_in & MASK
	return s if s != 0 else FALLBACK_SEED


static func draw(st: Dictionary) -> int:
	var x: int = int(st["rng"])
	x = x ^ ((x << 13) & MASK)
	x = x ^ (x >> 17)
	x = x ^ ((x << 5) & MASK)
	st["rng"] = x
	return x


static func below(st: Dictionary, n: int) -> int:
	return draw(st) % n
