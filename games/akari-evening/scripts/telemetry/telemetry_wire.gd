extends RefCounted
## Vendored from shared/foundry-telemetry, foundry-telemetry v2 (2026-12-19). Edit there, then run tools/sync_foundry_telemetry.py.
## Wire format helpers for the factory telemetry service (docs/FACTORY.md "Wire format" in the
## telemetry repo): base64url, the AAD string and the encrypted JSON envelope. Pure and static, so
## it is safe to call from a worker thread.

const Gcm := preload("telemetry_gcm.gd")

const MAX_CLEAR_BYTES := 16384
const _KID_RE := "^[A-Za-z0-9_-]{1,32}$"
const _KEY_RE := "^[A-Za-z0-9_-]+$"


static func b64url_encode(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").replace("=", "")


static func b64url_decode(text: String) -> PackedByteArray:
	if not _matches(_KEY_RE, text) or text.length() % 4 == 1:
		return PackedByteArray()
	var t := text.replace("-", "+").replace("_", "/")
	while t.length() % 4 != 0:
		t += "="
	return Marshalls.base64_to_raw(t)


static func aad(kid: String) -> PackedByteArray:
	return ("telemetry:v1:" + kid + ":POST:/v1/ingest").to_utf8_buffer()


## True when kid and key could produce a valid envelope (key is 32 raw bytes, base64url).
static func valid_credentials(key_b64: String, kid: String) -> bool:
	return _matches(_KID_RE, kid) and b64url_decode(key_b64).size() == 32


## Returns the outer JSON body as a String, or "" if anything is invalid. `nonce` must be 12
## fresh random bytes; callers inject it so tests can pin it.
static func envelope(plaintext: PackedByteArray, key_b64: String, kid: String, nonce: PackedByteArray) -> String:
	if plaintext.size() > MAX_CLEAR_BYTES or not valid_credentials(key_b64, kid):
		return ""
	var sealed := Gcm.seal(b64url_decode(key_b64), nonce, aad(kid), plaintext)
	if sealed.is_empty():
		return ""
	return JSON.stringify({"v": 1, "kid": kid, "nonce": b64url_encode(nonce), "ciphertext": b64url_encode(sealed)})


static func _matches(pattern: String, text: String) -> bool:
	var re := RegEx.new()
	re.compile(pattern)
	return re.search(text) != null
