extends SceneTree
## On iPhone the statistics may use only Apple's encryption: the add-on takes over the one way to
## send, and without its native part nothing is sent. A stand-in plays the native part here; the
## real one is tested on a Mac by shared/foundry-telemetry/apple/test/run.sh.

const AppleNet := preload("res://addons/foundry_apple_net/apple_net.gd")
const Telemetry := preload("res://scripts/telemetry/telemetry.gd")
const Core := preload("res://scripts/telemetry/telemetry_core.gd")
const Store := preload("res://scripts/telemetry/telemetry_store.gd")
const Gcm := preload("res://scripts/telemetry/telemetry_gcm.gd")
const Wire := preload("res://scripts/telemetry/telemetry_wire.gd")
const KEY := "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8" # published test key

class Native extends Object:
	var sent: Array = []
	var outcome := ""
	var starts := true
	var cancelled := 0

	func seal(key: String, nonce: String, aad: String, clear: String) -> String:
		return Marshalls.raw_to_base64(Gcm.seal(Marshalls.base64_to_raw(key), Marshalls.base64_to_raw(nonce), Marshalls.base64_to_raw(aad), Marshalls.base64_to_raw(clear)))

	func nonce() -> String:
		return Marshalls.raw_to_base64("0102030405060708090a0b0c".hex_decode())

	func send(url: String, body: String, _seconds: String) -> String:
		if starts:
			sent.append({"url": url, "body": body})
		return "started" if starts else ""

	func take() -> String:
		var done := outcome
		outcome = ""
		return done

	func cancel() -> String:
		cancelled += 1
		return ""

var failures := 0
var clock := 1797163200000


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _now() -> int:
	return clock


func _client() -> Node:
	for f in ["user://foundry_telemetry.json", "user://foundry_telemetry.json.tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var t: Node = Telemetry.new()
	root.add_child(t)
	t.core = Core.new({"endpoint": "https://statistics.example.test", "key": KEY, "kid": "v1", "app": "com.example.game", "environment": "development",
		"platform": "ios", "version": "1.1.0", "os": "18.0", "device": "mobile", "locale": "en"}, Store.new(), {"now_ms": _now})
	if t._flush_timer == null:
		t._flush_timer = Timer.new()
		t._flush_timer.one_shot = true
		t._flush_timer.timeout.connect(t._flush)
		t.add_child(t._flush_timer)
	return t


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var names: Array = []
	for line in FileAccess.get_file_as_string("res://project.godot").get_slice("[autoload]", 1).get_slice("\n[", 0).split("\n"):
		if line.contains("="):
			names.append(line.get_slice("=", 0))
	check(names.find("FoundryAppleNet") == names.find("FoundryTelemetry") + 1, "the add-on starts right after the statistics client")
	check(root.has_node("FoundryAppleNet") and root.get_node("FoundryAppleNet")._telemetry == null, "it does nothing away from an iPhone")

	# The native part is missing: nothing may be sent any other way.
	var t := _client()
	var a: Node = AppleNet.new()
	root.add_child(a)
	a.take_over(t, null)
	check(t._flush_timer.timeout.get_connections().size() == 1 and not t._flush_timer.timeout.is_connected(t._flush), "the engine's sender is cut off")
	clock += 600000
	t._flush_timer.timeout.emit()
	check(t.core.pending() > 0 and t._flight.is_empty() and not t._sealing and not t.core._in_flight, "without the native part nothing is sent, and events wait")
	a.free()
	t.free()

	t = _client()
	a = AppleNet.new()
	root.add_child(a)
	var native := Native.new()
	a.take_over(t, native)
	t._flush_timer.timeout.emit()
	check(native.sent.size() <= 1, "one send at most")
	clock += 600000
	if native.sent.is_empty():
		t._flush_timer.timeout.emit()
	check(native.sent.size() == 1 and native.sent[0]["url"] == "https://statistics.example.test/v1/ingest", "it sends to the configured address")
	var outer: Dictionary = JSON.parse_string(native.sent[0]["body"])
	var opened: Dictionary = Gcm.open(Wire.b64url_decode(KEY), Wire.b64url_decode(outer["nonce"]), Wire.aad("v1"), Wire.b64url_decode(outer["ciphertext"]))
	check(opened["ok"] and JSON.parse_string((opened["plaintext"] as PackedByteArray).get_string_from_utf8())["events"][0]["name"] == "first_open", "the envelope and statistics are unchanged")
	t._flush_timer.timeout.emit()
	check(native.sent.size() == 1, "nothing new while one is in the air")
	native.outcome = JSON.stringify({"status": 429, "retry_after": "120", "body": ""})
	a._process(0.0)
	check(t.core.pending() > 0 and t.core.next_delay_ms() == 120000, "a busy server is left alone as long as it asks")
	clock += 120000
	t._flush_timer.timeout.emit()
	native.outcome = JSON.stringify({"status": 202, "retry_after": "", "body": "{}"})
	a._process(0.0)
	check(native.sent.size() == 2 and t.core.pending() == 0 and not a.is_processing(), "accepted events leave the queue")

	t.core.allow_events(["level_complete"])
	t.core.track("level_complete", {"level": 1})
	clock += 600000
	native.starts = false
	t._flush_timer.timeout.emit()
	check(t.core.pending() == 1 and a._flight.is_empty() and not t.core._in_flight, "a send that cannot start is tried again later")
	native.starts = true
	clock += 3600000
	t._flush_timer.timeout.emit()
	check(native.sent.size() == 3, "and then goes out")
	t.core.set_consent(false)
	a._process(0.0)
	check(native.cancelled == 1 and a._flight.is_empty() and t.core.pending() == 0, "switching statistics off stops the send at once")
	clock += 600000
	t._flush_timer.timeout.emit()
	check(native.sent.size() == 3, "and nothing follows")
	a.free()
	t.free()
	native.free()
	print("test_apple_net failures = ", failures)
	quit(1 if failures else 0)
