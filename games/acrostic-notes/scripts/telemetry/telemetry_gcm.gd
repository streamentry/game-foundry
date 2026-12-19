extends RefCounted
## Vendored from shared/foundry-telemetry, foundry-telemetry v2 (2026-12-19). Edit there, then run tools/sync_foundry_telemetry.py.
## AES-256-GCM (NIST SP 800-38D) for Godot, 96-bit nonce, 128-bit tag.
##
## Godot's AESContext only offers ECB and CBC, so GCM is built here from the ECB block cipher:
## CTR keystream plus GHASH over GF(2^128). Verified against the NIST AES-256 test cases and
## against OpenSSL output in test-vectors/gcm.json and test-vectors/wire.json (the same wire
## vector the Swift, Kotlin, C# and TypeScript clients use). Not constant time and not meant
## for anything but the small telemetry batches (at most 16 KiB).
##
## seal() returns ciphertext || tag, or an empty array when key or nonce have the wrong size.
## open() returns {"ok": bool, "plaintext": PackedByteArray}.

const BLOCK := 16
const TAG_BYTES := 16
const _MASK63 := 0x7FFFFFFFFFFFFFFF
const _R := 0xE1 << 56 # GCM reduction constant, top byte 0xE1


static func seal(key: PackedByteArray, nonce: PackedByteArray, aad: PackedByteArray, plaintext: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	if key.size() != 32 or nonce.size() != 12:
		return out
	var ecb := AESContext.new()
	if ecb.start(AESContext.MODE_ECB_ENCRYPT, key) != OK:
		return out
	var h := ecb.update(_zeros(BLOCK))
	var j0 := nonce.duplicate()
	j0.append_array(PackedByteArray([0, 0, 0, 1]))
	var tag_mask := ecb.update(j0)
	var ciphertext := _ctr(ecb, nonce, plaintext)
	ecb.finish()
	var tag := _tag(h, aad, ciphertext, tag_mask)
	out = ciphertext
	out.append_array(tag)
	return out


static func open(key: PackedByteArray, nonce: PackedByteArray, aad: PackedByteArray, sealed: PackedByteArray) -> Dictionary:
	var fail := {"ok": false, "plaintext": PackedByteArray()}
	if key.size() != 32 or nonce.size() != 12 or sealed.size() < TAG_BYTES:
		return fail
	var ecb := AESContext.new()
	if ecb.start(AESContext.MODE_ECB_ENCRYPT, key) != OK:
		return fail
	var h := ecb.update(_zeros(BLOCK))
	var j0 := nonce.duplicate()
	j0.append_array(PackedByteArray([0, 0, 0, 1]))
	var tag_mask := ecb.update(j0)
	var ciphertext := sealed.slice(0, sealed.size() - TAG_BYTES)
	var tag := sealed.slice(sealed.size() - TAG_BYTES)
	var expect := _tag(h, aad, ciphertext, tag_mask)
	var diff := 0
	for i in TAG_BYTES:
		diff |= expect[i] ^ tag[i]
	if diff != 0:
		ecb.finish()
		return fail
	var plaintext := _ctr(ecb, nonce, ciphertext)
	ecb.finish()
	return {"ok": true, "plaintext": plaintext}


static func _zeros(n: int) -> PackedByteArray:
	var z := PackedByteArray()
	z.resize(n)
	return z


# CTR mode with counter blocks nonce || uint32(2), uint32(3), ... (block 1 is reserved for the tag).
static func _ctr(ecb: AESContext, nonce: PackedByteArray, data: PackedByteArray) -> PackedByteArray:
	var size := data.size()
	if size == 0:
		return PackedByteArray()
	var blocks := (size + BLOCK - 1) / BLOCK
	var counters := PackedByteArray()
	counters.resize(blocks * BLOCK)
	for b in blocks:
		var base := b * BLOCK
		for i in 12:
			counters[base + i] = nonce[i]
		var c := b + 2
		counters[base + 12] = (c >> 24) & 0xFF
		counters[base + 13] = (c >> 16) & 0xFF
		counters[base + 14] = (c >> 8) & 0xFF
		counters[base + 15] = c & 0xFF
	var stream := ecb.update(counters)
	var out := PackedByteArray()
	out.resize(size)
	for i in size:
		out[i] = data[i] ^ stream[i]
	return out


static func _tag(h: PackedByteArray, aad: PackedByteArray, ciphertext: PackedByteArray, tag_mask: PackedByteArray) -> PackedByteArray:
	var hh := _be64(h, 0)
	var hl := _be64(h, 8)
	var y := [0, 0]
	y = _absorb(y, hh, hl, aad)
	y = _absorb(y, hh, hl, ciphertext)
	var lens := PackedByteArray()
	lens.resize(BLOCK)
	_put_be64(lens, 0, aad.size() * 8)
	_put_be64(lens, 8, ciphertext.size() * 8)
	y = _mul(int(y[0]) ^ _be64(lens, 0), int(y[1]) ^ _be64(lens, 8), hh, hl)
	var tag := PackedByteArray()
	tag.resize(BLOCK)
	_put_be64(tag, 0, int(y[0]))
	_put_be64(tag, 8, int(y[1]))
	for i in BLOCK:
		tag[i] ^= tag_mask[i]
	return tag


static func _absorb(y: Array, hh: int, hl: int, data: PackedByteArray) -> Array:
	var size := data.size()
	var offset := 0
	while offset < size:
		var block := data.slice(offset, mini(offset + BLOCK, size))
		if block.size() < BLOCK:
			block.resize(BLOCK) # zero padded
		y = _mul(int(y[0]) ^ _be64(block, 0), int(y[1]) ^ _be64(block, 8), hh, hl)
		offset += BLOCK
	return y


# Multiply X by H in GF(2^128), both as big-endian (high, low) 64-bit halves. Bit 0 of the GCM
# bit string is the most significant bit of the first byte.
static func _mul(xh: int, xl: int, hh: int, hl: int) -> Array:
	var zh := 0
	var zl := 0
	var vh := hh
	var vl := hl
	for i in 128:
		var bit := (xh >> (63 - i)) & 1 if i < 64 else (xl >> (127 - i)) & 1
		if bit == 1:
			zh ^= vh
			zl ^= vl
		var lsb := vl & 1
		vl = ((vl >> 1) & _MASK63) | ((vh & 1) << 63)
		vh = (vh >> 1) & _MASK63
		if lsb == 1:
			vh ^= _R
	return [zh, zl]


static func _be64(bytes: PackedByteArray, at: int) -> int:
	var v := 0
	for i in 8:
		v = (v << 8) | bytes[at + i]
	return v


static func _put_be64(bytes: PackedByteArray, at: int, value: int) -> void:
	for i in 8:
		bytes[at + i] = (value >> (56 - 8 * i)) & 0xFF
