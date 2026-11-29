extends RefCounted
## Deterministic Park-Miller generator for Ripples scenario building (MM-007).
## Same seed, same sequence on every machine. Pure: state lives in the dictionary.

const MODULUS: int = 2147483647
const MULTIPLIER: int = 48271


static func seeded(seed_value: int) -> Dictionary:
	return {"s": absi(seed_value) % (MODULUS - 1) + 1}


static func advance(r: Dictionary) -> int:
	r["s"] = (int(r["s"]) * MULTIPLIER) % MODULUS
	return int(r["s"])


## Integer in [0, n).
static func pick(r: Dictionary, n: int) -> int:
	return advance(r) % maxi(n, 1)


## Returns a new array with the items in a seeded order.
static func shuffled(r: Dictionary, items: Array) -> Array:
	var out: Array = items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j: int = pick(r, i + 1)
		var held: Variant = out[i]
		out[i] = out[j]
		out[j] = held
	return out
