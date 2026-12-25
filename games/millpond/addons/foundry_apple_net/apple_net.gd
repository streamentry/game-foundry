extends Node
## Autoload "FoundryAppleNet", after "FoundryTelemetry". On iPhone it takes over sealing and sending
## the usage statistics, so both use only the encryption Apple's system provides (CryptoKit and
## URLSession). The game's App Store encryption answer depends on this: if the native part is
## missing, nothing is sent. There is deliberately no fallback to the engine's own encryption.
## The random ids of installs, sessions and events still come from the engine's random numbers.
## What is collected, when it is sent and the Settings switch stay with telemetry.gd and its core.

const SINGLETON := "FoundryAppleNet"
const TIMEOUT_SECONDS := "10"

var _telemetry: Node = null
var _native: Object = null
var _flight: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if OS.get_name() == "iOS":
		take_over(get_node_or_null("/root/FoundryTelemetry"), Engine.get_singleton(SINGLETON) if Engine.has_singleton(SINGLETON) else null)


## Replaces the client's one way to send. `native` null means statistics stay unsent.
func take_over(telemetry: Node, native: Object) -> void:
	if telemetry == null or not telemetry.available():
		return
	_telemetry = telemetry
	_native = native
	var timer: Timer = telemetry._flush_timer
	if timer.timeout.is_connected(telemetry._flush):
		timer.timeout.disconnect(telemetry._flush)
	timer.timeout.connect(_flush)


func _flush() -> void:
	if _native == null or not _flight.is_empty() or not _telemetry.consent():
		return
	var core: RefCounted = _telemetry.core
	var batch: Dictionary = core.prepare_batch()
	if batch.is_empty():
		_telemetry._schedule()
		return
	var body := _envelope(core, batch["clear"])
	if body == "" or _native.send(core.endpoint_url(), body, TIMEOUT_SECONDS) != "started":
		core.abort_flight(batch)
		_telemetry._schedule()
		return
	_flight = batch
	set_process(true)


func _process(_delta: float) -> void:
	# Switched off (or off and on again) while sending: stop at once and forget the answer.
	if not _telemetry.consent() or int(_flight["generation"]) != _telemetry.core.generation():
		_native.cancel()
		_land(0, "", "")
		return
	var outcome: String = _native.take()
	if outcome == "":
		return
	var parsed: Variant = JSON.parse_string(outcome)
	var reply: Dictionary = parsed if parsed is Dictionary else {}
	_land(int(reply.get("status", 0)), str(reply.get("retry_after", "")), str(reply.get("body", "")))


func _land(status: int, retry_after: String, body: String) -> void:
	var batch := _flight
	_flight = {}
	set_process(false)
	# After an off and on, a newer batch cannot be in flight yet: only this node sends.
	_telemetry.core.finish_flight(batch, status, retry_after, body)
	_telemetry._schedule()


## The same envelope as telemetry_wire.gd, sealed by CryptoKit.
func _envelope(core: RefCounted, clear: PackedByteArray) -> String:
	var wire: GDScript = core.Wire
	var kid := str(core._cfg["kid"])
	var nonce := Marshalls.base64_to_raw(_native.nonce())
	if nonce.size() != 12:
		return ""
	var sealed: String = _native.seal(Marshalls.raw_to_base64(wire.b64url_decode(str(core._cfg["key"]))), Marshalls.raw_to_base64(nonce),
		Marshalls.raw_to_base64(wire.aad(kid)), Marshalls.raw_to_base64(clear))
	if sealed == "":
		return ""
	return JSON.stringify({"v": 1, "kid": kid, "nonce": wire.b64url_encode(nonce), "ciphertext": wire.b64url_encode(Marshalls.base64_to_raw(sealed))})
