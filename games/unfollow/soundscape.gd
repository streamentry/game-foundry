extends Node
## Original synthesized soundscape. No recordings, external assets or network.
var bed: AudioStreamPlayer
var calm_bed: AudioStreamPlayer
var cue: AudioStreamPlayer
var release_cue: AudioStreamWAV
var quiet_cue: AudioStreamWAV
var enabled := true
var started := false

func _ready() -> void:
	bed = AudioStreamPlayer.new()
	calm_bed = AudioStreamPlayer.new()
	cue = AudioStreamPlayer.new()
	add_child(bed)
	add_child(calm_bed)
	add_child(cue)
	bed.stream = _sound(2.0, 0)
	calm_bed.stream = _sound(2.0, 1)
	quiet_cue = _sound(0.22, 2)
	release_cue = _sound(1.15, 3)
	bed.volume_db = -34.0
	calm_bed.volume_db = -44.0
	cue.volume_db = -12.0

func _sound(seconds: float, kind: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := int(seconds * float(stream.mix_rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var looped := kind <= 1
	for i in count:
		var t := float(i) / float(stream.mix_rate)
		var envelope := minf(1.0, t * 35.0) * pow(maxf(0.0, 1.0 - t / seconds), 2.0)
		var wave := 0.0
		match kind:
			0:
				# Periodic low city texture, no harsh notification imitations.
				wave = sin(TAU * 53.5 * t) * 0.28 + sin(TAU * 71.0 * t) * 0.18
				wave += sin(TAU * 139.5 * t + sin(TAU * 1.5 * t)) * 0.10
				envelope = 0.75 + sin(TAU * 0.5 * t) * 0.15
			1:
				# Sparse sustained harmonic air; loop frequencies are integral cycles.
				wave = sin(TAU * 130.5 * t) * 0.22 + sin(TAU * 196.0 * t) * 0.14
				wave += sin(TAU * 261.5 * t) * 0.08
				envelope = 0.7 + sin(TAU * 0.5 * t) * 0.12
			2:
				wave = sin(TAU * 523.25 * t) * 0.42 + sin(TAU * 784.0 * t) * 0.16
			3:
				for j in 3:
					var note_time := t - float(j) * 0.085
					if note_time >= 0.0:
						var hz: float = [261.63, 392.0, 523.25][j]
						var note_env := minf(1.0, note_time * 35.0) * exp(-3.2 * note_time)
						wave += sin(TAU * hz * note_time) * note_env * 0.22
		bytes.encode_s16(i * 2, int(clampf(wave * envelope, -1.0, 1.0) * 6000.0))
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = count
	return stream

func begin() -> void:
	started = true
	if enabled:
		if not bed.playing:
			bed.play()
		if not calm_bed.playing:
			calm_bed.play()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		suspend()
	elif started:
		begin()

func update_pressure(pressure: float, quiet: float) -> void:
	bed.volume_db = lerpf(-38.0, -20.0, clampf(pressure / 100.0 + 0.2 - quiet * 0.45, 0.0, 1.0))
	calm_bed.volume_db = lerpf(-45.0, -26.0, clampf(quiet * (1.0 - pressure / 125.0), 0.0, 1.0))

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
	calm_bed.stop()
	cue.stop()
