extends RefCounted
const SafeFile = preload("res://scripts/safe_file.gd")
## Sound and haptic feedback for Control-based puzzle boards (Godot 4.7).
##
## One call per game event, made from motion.gd so every game is wired the same
## way and feedback still fires when "Reduce motion" is on:
##   tap    press of a cell or button      place  a mark or piece is set
##   error  a rule is broken               chime  a row, region or word completes
##   solve  the board is solved            page   moving to another level
## Sounds are CC0 Kenney clips levelled into res://assets/sfx/ (built by
## tools/store_catalog/sfx.py; credits in assets/sfx/CREDITS.txt). Haptics use Input.vibrate_handheld, which is a
## no-op on desktop. Players can turn Sound and Vibration off separately; the
## choice is saved in user://feedback.json. On iOS the default audio session
## respects the ring/silent switch.

const Display = preload("res://scripts/display.gd")
const SETTINGS_PATH := "user://feedback.json"
const KINDS: Array[String] = ["tap", "place", "error", "chime", "solve", "page"]
## Same event repeated faster than this is skipped (avoids machine-gun clicks).
const MIN_GAP_MS := 45
const PLAYERS := 4
## Haptic patterns: [delay_ms, duration_ms, amplitude 0..1] per pulse.
const HAPTICS := {
	"tap": [[0, 8, 0.25]],
	"place": [[0, 14, 0.45]],
	"error": [[0, 22, 0.6], [90, 22, 0.6]],
	"chime": [[0, 16, 0.5], [70, 16, 0.6]],
	"solve": [[0, 18, 0.5], [110, 18, 0.7], [220, 40, 1.0]],
	"page": [],
}

static var sound_on := true
static var haptics_on := true
static var _loaded := false
static var _holder: Node = null
static var _next_player := 0
static var _last_ms := {}
## Nothing plays until the player has touched the screen once (QA checklist S2: no sound on
## launch without a tap), even when a saved board is reopened with its usual effects.
## motion.gd arms it on every finger-down, press and board tap.
static var _armed := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	if typeof(data.get("sound")) == TYPE_BOOL:
		sound_on = data["sound"]
	if typeof(data.get("haptics")) == TYPE_BOOL:
		haptics_on = data["haptics"]


static func save_settings() -> void:
	if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"sound": sound_on, "haptics": haptics_on})):
		push_warning("Feedback settings could not be saved.")


static func set_sound(on: bool) -> void:
	load_settings()
	sound_on = on
	save_settings()


static func set_haptics(on: bool) -> void:
	load_settings()
	haptics_on = on
	save_settings()


## The player has touched the screen: feedback may play from now on.
static func arm() -> void:
	_armed = true


## Play the sound and haptic pattern for one event. `from` is any node in the scene.
static func play(kind: String, from: Node) -> void:
	if not KINDS.has(kind) or from == null or not from.is_inside_tree() or not _armed:
		return
	load_settings()
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(kind, -100000)) < MIN_GAP_MS:
		return
	_last_ms[kind] = now
	if sound_on:
		_play_sound(kind, from)
	if haptics_on:
		_vibrate(kind, from)


## Loaded through Godot's resource cache; nothing is held in static state, so
## the sounds are released with the scene.
static func stream(kind: String) -> AudioStream:
	var path := "res://assets/sfx/%s.wav" % kind
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


static func _play_sound(kind: String, from: Node) -> void:
	var s := stream(kind)
	if s == null:
		return
	var holder := _ensure_holder(from)
	if holder == null or holder.get_child_count() == 0:
		return
	var player := holder.get_child(_next_player % holder.get_child_count()) as AudioStreamPlayer
	_next_player += 1
	player.stream = s
	# Headless runs (tests, CI) have no speaker; playing there only leaves live
	# playbacks behind at quit, so stop short of play().
	if DisplayServer.get_name() == "headless":
		return
	player.play()


## Players live under the scene's top node (adding to the root while the scene is
## still entering the tree would fail), and are rebuilt if that scene is freed.
static func _ensure_holder(from: Node) -> Node:
	if is_instance_valid(_holder) and _holder.is_inside_tree():
		return _holder
	var top := from
	while top.get_parent() != null and top.get_parent() != from.get_tree().root:
		top = top.get_parent()
	_holder = Node.new()
	_holder.name = "FeedbackAudio"
	for i in range(PLAYERS):
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		_holder.add_child(player)
	top.add_child(_holder)
	return _holder


static func _vibrate(kind: String, from: Node) -> void:
	if not (OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")):
		return
	for pulse in HAPTICS.get(kind, []):
		var delay_ms: int = int(pulse[0])
		if delay_ms <= 0:
			Input.vibrate_handheld(int(pulse[1]), float(pulse[2]))
		else:
			var timer := from.get_tree().create_timer(delay_ms / 1000.0, true, false, true)
			timer.timeout.connect(Input.vibrate_handheld.bind(int(pulse[1]), float(pulse[2])))


## Adds "Sound" and "Vibration" switches (then "Larger text" and "High contrast",
## see display.gd) right after the game's "Reduce motion"
## switch (and its explanation line, if any), copying its look. Call once after
## the UI is built. Returns the two new buttons (empty if no anchor was found).
static func attach_toggles(root: Node) -> Array:
	if root == null or not root.is_inside_tree():
		return []
	load_settings()
	var anchor := _find_motion_toggle(root)
	if anchor == null:
		return []
	var parent := anchor.get_parent()
	var after: Node = anchor
	var next_index := anchor.get_index() + 1
	if next_index < parent.get_child_count():
		var next := parent.get_child(next_index)
		if next is Label and _mentions_motion(next):
			after = next
	var made: Array = []
	var specs := [
		["Sound", sound_on, "Plays soft sounds for taps, mistakes and solved boards.", set_sound],
		["Vibration", haptics_on, "Gives a light vibration for taps, mistakes and solved boards.", set_haptics],
	]
	for spec in specs:
		var button := anchor.duplicate(0) as BaseButton
		button.name = "Feedback%sToggle" % spec[0]
		button.text = spec[0]
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
		button.set_pressed_no_signal(spec[1])
		button.accessibility_name = spec[0]
		button.accessibility_description = spec[2]
		button.toggled.connect(spec[3])
		parent.add_child(button)
		parent.move_child(button, after.get_index() + 1)
		after = button
		made.append(button)
	# Larger text and High contrast follow, and saved display settings apply now.
	Display.attach_toggles(root, made[-1])
	return made


static func _find_motion_toggle(node: Node) -> BaseButton:
	if node is BaseButton and (node as BaseButton).toggle_mode and _mentions_motion(node):
		return node
	for child in node.get_children():
		var found := _find_motion_toggle(child)
		if found != null:
			return found
	return null


## True for the "Reduce motion" switch or its explanation in any language: the English key
## (auto-translated controls keep it in `text`), its translation, or the node's name.
static func _mentions_motion(node: Node) -> bool:
	var text := str(node.get("text"))
	if text.to_lower().contains("motion") or str(node.name).to_lower().contains("motion"):
		return true
	var caption := str(TranslationServer.translate("Reduce motion"))
	return caption != "Reduce motion" and text.contains(caption)
