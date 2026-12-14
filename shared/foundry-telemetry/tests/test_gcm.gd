extends SceneTree
## AES-256-GCM against NIST SP 800-38D test cases 14 and 16 (the AES-256 ones), the OpenSSL
## vectors in test-vectors/gcm.json, and the cross-language wire vector shared with the other SDKs.

const Gcm := preload("../telemetry_gcm.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_nist()
	_openssl_vectors()
	_wire_vector()
	_tamper()
	_bad_sizes()
	_speed()
	print("test_gcm: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _hex(h: String) -> PackedByteArray:
	return h.hex_decode()


func _nist() -> void:
	# Test case 14: zero key, zero IV, one zero block.
	var z32 := _hex("00".repeat(32))
	var sealed := Gcm.seal(z32, _hex("00".repeat(12)), PackedByteArray(), _hex("00".repeat(16)))
	_expect(sealed.hex_encode() == "cea7403d4d606b6e074ec5d3baf39d18" + "d0d1c8a799996bf0265b98b5d48ab919", "NIST case 14")
	# Test case 16: AAD and a 60 byte plaintext (partial final block).
	var key := _hex("feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308")
	var iv := _hex("cafebabefacedbaddecaf888")
	var pt := _hex("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39")
	var aad := _hex("feedfacedeadbeeffeedfacedeadbeefabaddad2")
	var want := "522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662" + "76fc6ece0f4e1768cddf8853bb2d551b"
	sealed = Gcm.seal(key, iv, aad, pt)
	_expect(sealed.hex_encode() == want, "NIST case 16")
	var opened := Gcm.open(key, iv, aad, sealed)
	_expect(opened["ok"] and (opened["plaintext"] as PackedByteArray) == pt, "NIST case 16 opens")


func _openssl_vectors() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://test-vectors/gcm.json"))
	var cases: Array = data["cases"]
	_expect(cases.size() >= 10, "vector file has cases")
	for i in cases.size():
		var c: Dictionary = cases[i]
		var sealed := Gcm.seal(_hex(c["key"]), _hex(c["nonce"]), _hex(c["aad"]), _hex(c["plaintext"]))
		_expect(sealed.hex_encode() == c["sealed"], "openssl vector %d (len %d)" % [i, str(c["plaintext"]).length() / 2])
		var opened := Gcm.open(_hex(c["key"]), _hex(c["nonce"]), _hex(c["aad"]), _hex(c["sealed"]))
		_expect(opened["ok"] and (opened["plaintext"] as PackedByteArray) == _hex(c["plaintext"]), "openssl vector %d opens" % i)


func _wire_vector() -> void:
	var v: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://test-vectors/wire.json"))
	var key := _b64url(v["key"])
	var nonce := _b64url(v["nonce"])
	var sealed := Gcm.seal(key, nonce, String(v["aad"]).to_utf8_buffer(), String(v["plaintext"]).to_utf8_buffer())
	_expect(sealed == _b64url(v["ciphertext"]), "wire vector shared with Node/Swift/Kotlin/C# clients")


func _b64url(s: String) -> PackedByteArray:
	var t := s.replace("-", "+").replace("_", "/")
	while t.length() % 4 != 0:
		t += "="
	return Marshalls.base64_to_raw(t)


func _tamper() -> void:
	var key := _hex("00".repeat(32))
	var nonce := _hex("01".repeat(12))
	var sealed := Gcm.seal(key, nonce, "aad".to_utf8_buffer(), "hello".to_utf8_buffer())
	var bad := sealed.duplicate()
	bad[0] ^= 1
	_expect(not Gcm.open(key, nonce, "aad".to_utf8_buffer(), bad)["ok"], "flipped ciphertext bit rejected")
	var bad_tag := sealed.duplicate()
	bad_tag[bad_tag.size() - 1] ^= 1
	_expect(not Gcm.open(key, nonce, "aad".to_utf8_buffer(), bad_tag)["ok"], "flipped tag bit rejected")
	_expect(not Gcm.open(key, nonce, "other".to_utf8_buffer(), sealed)["ok"], "different AAD rejected")


func _bad_sizes() -> void:
	_expect(Gcm.seal(_hex("00".repeat(16)), _hex("00".repeat(12)), PackedByteArray(), PackedByteArray()).is_empty(), "16 byte key refused")
	_expect(Gcm.seal(_hex("00".repeat(32)), _hex("00".repeat(8)), PackedByteArray(), PackedByteArray()).is_empty(), "8 byte nonce refused")


func _speed() -> void:
	var key := _hex("00".repeat(32))
	var nonce := _hex("02".repeat(12))
	var body := PackedByteArray()
	body.resize(16384)
	var t := Time.get_ticks_msec()
	var sealed := Gcm.seal(key, nonce, "x".to_utf8_buffer(), body)
	var ms := Time.get_ticks_msec() - t
	print("seal 16 KiB took %d ms" % ms)
	_expect(sealed.size() == 16384 + 16, "16 KiB seals")
