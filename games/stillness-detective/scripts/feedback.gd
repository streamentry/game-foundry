extends RefCounted
## Soft sound and light touch for Stillness Detective. Each player action maps to
## one event: a sound clip and a short vibration. Nothing plays unless the player
## acted, and the sound and vibration switches are checked before anything fires.
## play() returns what it did so tests can check it headless.

const SOUND_DIR: String = "res://assets/sfx/"
const SOUND_EXT: String = ".wav"
const VOLUME_DB: float = -10.0
const PLAYER_NAME: String = "FeedbackPlayer"

## Event name to sound clip name in SOUND_DIR.
const EVENTS: Dictionary = {"clue": "chime", "solve": "solve", "wrong": "error", "next": "page"}
## Vibration length in milliseconds per event; zero means no vibration.
const HAPTICS_MS: Dictionary = {"clue": 18, "solve": 60, "wrong": 0, "next": 0}


## Plays the feedback for one event. Returns {"sound": path or "", "vibrate_ms": int}.
static func play(event: String, from: Node, sound_on: bool, haptics_on: bool) -> Dictionary:
	var result: Dictionary = {"sound": "", "vibrate_ms": 0}
	if not EVENTS.has(event):
		return result
	if sound_on and from != null:
		var path: String = sound_path(event)
		var player: AudioStreamPlayer = _player_for(from)
		var stream: AudioStream = load(path) as AudioStream
		if stream != null:
			player.stream = stream
			player.play()
			result["sound"] = path
	var ms: int = int(HAPTICS_MS[event])
	if haptics_on and ms > 0:
		Input.vibrate_handheld(ms)
		result["vibrate_ms"] = ms
	return result


## The resource path of an event's sound clip, or "" for an unknown event.
static func sound_path(event: String) -> String:
	if not EVENTS.has(event):
		return ""
	return SOUND_DIR + String(EVENTS[event]) + SOUND_EXT


## One AudioStreamPlayer per host node, created the first time it is needed.
static func _player_for(from: Node) -> AudioStreamPlayer:
	var existing: Node = from.get_node_or_null(PLAYER_NAME)
	if existing is AudioStreamPlayer:
		return existing
	var player := AudioStreamPlayer.new()
	player.name = PLAYER_NAME
	player.bus = "Master"
	player.volume_db = VOLUME_DB
	from.add_child(player)
	return player
