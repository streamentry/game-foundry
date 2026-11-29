extends Node
## Original, deliberately restrained synthesized sound. No asset downloads.
var bed: AudioStreamPlayer
var cue: AudioStreamPlayer
var release_cue: AudioStreamWAV
var quiet_cue: AudioStreamWAV
var enabled := true
var started := false

func _ready() -> void:
	bed = AudioStreamPlayer.new()
	cue = AudioStreamPlayer.new()
	add_child(bed)
	add_child(cue)
	bed.stream = _tone(2.0, 90.0, true)
	bed.volume_db = -32.0
	quiet_cue = _tone(0.14, 440.0, false)
	release_cue = _tone(0.65, 262.0, false)

func _tone(seconds: float, hz: float, looped: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := int(seconds * float(stream.mix_rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / float(stream.mix_rate)
		var envelope := 1.0 if looped else minf(1.0, t * 40.0) * pow(1.0 - t / seconds, 2.0)
		var wave := sin(TAU * hz * t) * 0.65 + sin(TAU * hz * 2.0 * t) * 0.20
		bytes.encode_s16(i * 2, int(wave * envelope * 3600.0))
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = count
	return stream

func begin() -> void:
	started = true
	if enabled and not bed.playing:
		bed.play()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		bed.stop()
		cue.stop()
	elif started:
		begin()

func update_pressure(pressure: float, quiet: float) -> void:
	bed.volume_db = lerpf(-42.0, -22.0, clampf(pressure / 100.0 + 0.2 - quiet * 0.15, 0.0, 1.0))

func conversion() -> void:
	if enabled and not cue.playing:
		cue.stream = quiet_cue
		cue.play()

func release_sound() -> void:
	if enabled:
		cue.stream = release_cue
		cue.play()

func suspend() -> void:
	bed.stop()
	cue.stop()
