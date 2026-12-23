extends SceneTree
## The real CryptoKit and URLSession code, driven by the real statistics client.

const Telemetry := preload("res://telemetry.gd")
const Core := preload("res://telemetry_core.gd")
const Gcm := preload("res://telemetry_gcm.gd")
const Wire := preload("res://telemetry_wire.gd")
const AppleNet := preload("res://apple_net.gd")
const KEY := "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8" # published test key

var checks := 0
var failures := 0
var net: Object


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)


func b64(b: PackedByteArray) -> String:
	return "" if b.is_empty() else Marshalls.raw_to_base64(b) # Godot logs an error for empty input


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	expect(Engine.has_singleton("FoundryAppleNet"), "the singleton registers")
	net = Engine.get_singleton("FoundryAppleNet")
	_vectors()
	_bad_input()
	await _sending()
	await _client()
	print("test_native checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _seal(key: PackedByteArray, nonce: PackedByteArray, aad: PackedByteArray, clear: PackedByteArray) -> PackedByteArray:
	var s: String = net.seal(b64(key), b64(nonce), b64(aad), b64(clear))
	return Marshalls.base64_to_raw(s) if s != "" else PackedByteArray()


func _vectors() -> void:
	var nist := _seal("feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308".hex_decode(), "cafebabefacedbaddecaf888".hex_decode(),
		"feedfacedeadbeeffeedfacedeadbeefabaddad2".hex_decode(),
		"d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39".hex_decode())
	expect(nist.hex_encode() == "522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662" + "76fc6ece0f4e1768cddf8853bb2d551b", "NIST case 16")
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://test-vectors/gcm.json"))["cases"]
	for i in cases.size():
		var c: Dictionary = cases[i]
		expect(_seal(c["key"].hex_decode(), c["nonce"].hex_decode(), c["aad"].hex_decode(), c["plaintext"].hex_decode()).hex_encode() == c["sealed"], "OpenSSL vector %d" % i)
	var v: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://test-vectors/wire.json"))
	expect(Wire.b64url_encode(_seal(Wire.b64url_decode(v["key"]), Wire.b64url_decode(v["nonce"]), v["aad"].to_utf8_buffer(), v["plaintext"].to_utf8_buffer())) == v["ciphertext"], "the vector shared with the other clients")
	var big := PackedByteArray()
	big.resize(16384)
	for i in big.size():
		big[i] = i * 7 % 256
	var k := "11".repeat(32).hex_decode()
	var n := "22".repeat(12).hex_decode()
	expect(_seal(k, n, PackedByteArray(), big) == Gcm.seal(k, n, PackedByteArray(), big), "16 KiB, the largest batch, matches the engine's result")


func _bad_input() -> void:
	expect(net.seal(b64("00".repeat(16).hex_decode()), b64("00".repeat(12).hex_decode()), "", "") == "", "a short key is refused")
	expect(net.seal(b64("00".repeat(32).hex_decode()), b64("00".repeat(8).hex_decode()), "", "") == "", "a short nonce is refused")
	expect(Marshalls.base64_to_raw(net.nonce()).size() == 12 and net.nonce() != net.nonce(), "each nonce is fresh and 12 bytes")
	expect(net.seal("not base64!", "", "", "") == "", "junk is refused")
	for url in ["http://example.com/x", "ftp://127.0.0.1/x", "", "https://", "file:///etc/hosts"]:
		expect(net.send(url, "{}", "20") == "", "refused address: " + url)
	for i in 2000:
		net.seal("ü✓", "ü", "ü", "ü")
	expect(net.take() == "", "nothing to take before a send")


func _url(kind: String) -> String:
	return "http://127.0.0.1:%s/%s" % [OS.get_environment("NET_PORT"), kind]


func _wait(seconds := 20.0) -> Dictionary:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		var s: String = net.take()
		if s != "":
			return JSON.parse_string(s)
		await process_frame
	return {}


func _seen() -> Array:
	var out := []
	var dir := OS.get_environment("NET_SEEN")
	for f in DirAccess.get_files_at(dir):
		out.append(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f))))
	return out


func _sending() -> void:
	expect(net.send(_url("ok/v1/ingest"), '{"n":"é"}', "20") == "started", "a send starts")
	var r := await _wait()
	expect(r.get("status") == 202.0 and JSON.parse_string(r["body"])["accepted"] == 1.0, "202 and its body come back")
	var first: Dictionary = _seen()[0]
	expect(first["body"] == '{"n":"é"}' and first["headers"]["content-type"] == "application/json", "body and type arrive intact")
	expect(first["headers"].get("accept-language") == "en", "the player's languages are not sent")
	expect(first["headers"].keys().all(func(k: String) -> bool: return k in ["host", "content-type", "content-length", "user-agent", "accept", "accept-language", "accept-encoding", "connection"]), "no other header is added: %s" % [first["headers"].keys()])
	expect(first["headers"]["user-agent"] == "FoundryTelemetry", "the user agent says nothing about the device")
	expect(net.take() == "", "an outcome is given once")
	net.send(_url("busy/x"), "{}", "20")
	r = await _wait()
	expect(r.get("status") == 429.0 and r["retry_after"] == "120", "retry-after comes back")
	expect(not _seen()[1]["headers"].has("cookie"), "no cookie is kept between sends")
	var before := _seen().size()
	net.send(_url("moved/x"), "{}", "20")
	r = await _wait()
	expect(r.get("status") == 302.0 and _seen().size() == before + 1, "a redirect is not followed")
	net.send(_url("big/x"), "{}", "20")
	r = await _wait()
	expect(r.get("status") == 0.0, "an oversized answer counts as a failure")
	net.send(_url("slow/x"), "{}", "1")
	r = await _wait(20.0)
	expect(r.get("status") == 0.0, "a slow server times out")
	net.send(_url("slow/x"), "{}", "20")
	await create_timer(0.3).timeout
	net.cancel()
	await create_timer(0.5).timeout
	expect(net.take() == "", "a cancelled send reports nothing")
	for i in 100:
		net.send(_url("slow/x"), "{}", "20")
		net.cancel()
	expect(net.take() == "", "starting and stopping at once leaves nothing behind")
	net.send(_url("slow/x"), "{}", "20")
	net.send(_url("ok/x"), "{}", "20")
	r = await _wait(20.0)
	expect(r.get("status") == 202.0, "a new send replaces the old one")
	await create_timer(0.3).timeout
	expect(net.take() == "", "and the old one never answers")
	net.send("https://127.0.0.1:1/x", "{}", "3")
	r = await _wait(20.0)
	expect(r.get("status") == 0.0, "no connection is a failure, not a crash")


func _client() -> void:
	for f in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	var t := Telemetry.new()
	t.name = "FoundryTelemetry"
	root.add_child(t)
	var core := Core.new({"endpoint": "https://placeholder.test", "key": KEY, "kid": "v1", "app": "com.example.game", "environment": "development", "platform": "ios",
		"version": "1.1.0", "os": "18.0", "device": "mobile", "locale": "en"}, preload("res://telemetry_store.gd").new())
	expect(core.available(), "the test client is configured")
	if t._flush_timer == null: # no build config here, so build the timer the client would have made
		t._flush_timer = Timer.new()
		t._flush_timer.one_shot = true
		t._flush_timer.timeout.connect(t._flush)
		t.add_child(t._flush_timer)
	core._cfg["endpoint"] = _url("ok")
	t.core = core
	var a := AppleNet.new()
	root.add_child(a)
	a.take_over(t, net)
	expect(not t._flush_timer.timeout.is_connected(t._flush), "the engine's sender is disconnected")
	var before := _seen().size()
	expect(core.pending() > 0, "first_open waits")
	core._due_at = 0
	t._schedule()
	var until := Time.get_ticks_msec() + 20000
	while core.pending() > 0 and Time.get_ticks_msec() < until:
		await process_frame
	expect(core.pending() == 0, "the queue empties after 202")
	var sent: Dictionary = _seen()[before]
	var outer: Dictionary = JSON.parse_string(sent["body"])
	expect(sent["path"] == "/ok/v1/ingest" and outer.size() == 4 and outer["v"] == 1.0 and outer["kid"] == "v1", "same address and envelope as before")
	var opened := Gcm.open(Wire.b64url_decode(KEY), Wire.b64url_decode(outer["nonce"]), Wire.aad("v1"), Wire.b64url_decode(outer["ciphertext"]))
	expect(opened["ok"], "the other implementation can open it")
	var inner: Dictionary = JSON.parse_string((opened["plaintext"] as PackedByteArray).get_string_from_utf8())
	expect(inner["app"] == "com.example.game" and inner["events"][0]["name"] == "first_open", "the same statistics as before")
	core._cfg["endpoint"] = _url("slow")
	t.track("level_complete", {"level": 1})
	core._due_at = 0
	t._schedule()
	await create_timer(0.6).timeout
	expect(not a._flight.is_empty(), "a slow send is in the air")
	core.set_consent(false)
	await process_frame
	await process_frame
	expect(a._flight.is_empty() and core.pending() == 0 and not a.is_processing(), "switching off stops it at once")
	a.queue_free()
	t.queue_free()
	await process_frame
