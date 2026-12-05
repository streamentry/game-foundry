extends RefCounted
## Gentle vibration for gate, clear and crash (QA S3). Pulses are [delay_ms, duration_ms, amplitude 0..1].
## play() never calls the device when vibration is off, on desktop or headless.
const PATTERNS: Dictionary = {
	"gate": [[0, 12, 0.35]],
	"clear": [[0, 18, 0.5], [120, 18, 0.65], [240, 30, 0.8]],
	"crash": [[0, 24, 0.55], [110, 24, 0.55]],
}


static func pattern(kind: String) -> Array:
	if not PATTERNS.has(kind):
		return []
	return (PATTERNS[kind] as Array).duplicate(true)


static func should_fire(enabled: bool, platform_supported: bool) -> bool:
	return enabled and platform_supported


static func platform_ok() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return OS.has_feature("mobile")


static func play(kind: String, enabled: bool, host: Node) -> bool:
	if not should_fire(enabled, platform_ok()):
		return false
	var pulses: Array = pattern(kind)
	if pulses.is_empty() or host == null or not host.is_inside_tree():
		return false
	for pulse: Array in pulses:
		var delay_ms: int = int(pulse[0])
		var duration_ms: int = int(pulse[1])
		var amplitude: float = float(pulse[2])
		if delay_ms <= 0:
			Input.vibrate_handheld(duration_ms, amplitude)
		else:
			host.get_tree().create_timer(delay_ms / 1000.0).timeout.connect(
				func() -> void: Input.vibrate_handheld(duration_ms, amplitude)
			)
	return true
