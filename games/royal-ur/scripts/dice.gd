extends RefCounted
## The app dice. Every app throw of a game follows from one seed chosen before the first move:
## throw number i (from 0) is the number of set bits among the four lowest bits of the first
## byte of SHA-256("ur:<seed>:<i>"). That gives 0..4 with chances 1, 4, 6, 4, 1 in 16, the same
## as four two-sided dice. The code shown during the game is the first 8 hex characters of
## SHA-256("ur-seed:<seed>"). API: see rules.gd.

## Seeds are below 2^53, so that they survive JSON and other number types exactly.
const SEED_LIMIT := 1 << 53


static func throw_text(seed_value: int, index: int) -> String:
	return "ur:%d:%d" % [seed_value, index]


static func code_text(seed_value: int) -> String:
	return "ur-seed:%d" % seed_value


## Which of the four dice show a marked tip. The number of true entries is the throw.
static func faces(seed_value: int, index: int) -> Array:
	var byte := int(throw_text(seed_value, index).sha256_buffer()[0])
	return [(byte & 1) != 0, (byte & 2) != 0, (byte & 4) != 0, (byte & 8) != 0]


static func throw_at(seed_value: int, index: int) -> int:
	var byte := int(throw_text(seed_value, index).sha256_buffer()[0])
	return (byte & 1) + ((byte >> 1) & 1) + ((byte >> 2) & 1) + ((byte >> 3) & 1)


static func code(seed_value: int) -> String:
	return code_text(seed_value).sha256_text().left(8)


## A new seed from the system's random generator. Nothing else feeds it.
static func new_seed() -> int:
	var bytes := Crypto.new().generate_random_bytes(8)
	var value := 0
	for i in 8:
		value = (value << 8) | int(bytes[i])
	return value & (SEED_LIMIT - 1)
