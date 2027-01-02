extends Node
## Vendored from shared/foundry-telemetry, foundry-telemetry v3 (2026-12-30). Edit there, then run tools/sync_foundry_telemetry.py.
## Usage telemetry for a Godot game, run as the autoload "FoundryTelemetry" that
## tools/sync_foundry_telemetry.py registers. It owns the HTTP request, timers, app lifecycle hooks
## and the Settings switch around telemetry_core.gd. See README.md.
##
## On by default (owner decision 2026-12-19): a build with config starts sending coarse usage events
## on first launch, with no prompt. The "Share anonymous usage statistics" switch turns it off; that
## wipes the queue and install id, cancels a send in flight and stays off across launches. Without
## build-time config (res://telemetry.cfg, never committed) available() is false, no switch is shown
## and nothing is stored or sent.
##
## The switch appears by itself right after the parlor-kit "High contrast" switch
## (DisplayHighContrastToggle) wherever a game builds its display settings. A game without those
## switches calls one of:
##   Telemetry.switch_after(existing_toggle)   # copies the look of a toggle the game already shows
##   Telemetry.switch_in(container)            # plain CheckButton at the end of a container
## with `const Telemetry := preload("res://scripts/telemetry/telemetry.gd")`.
##
## The same places also get a "Privacy policy" button, in every build (with or without config):
## Google Play and Apple 5.1.1(i) ask for the policy inside the app. It goes right under the switch,
## or where the switch would be. A game that already has its own button named PrivacyButton keeps
## that one. A game that draws its screens by hand calls Telemetry.privacy_link_in(self) and places it.

const Core := preload("telemetry_core.gd")
const Store := preload("telemetry_store.gd")

const CONFIG_PATH := "res://telemetry.cfg"
const HEARTBEAT_SECONDS := 60.0
const REQUEST_TIMEOUT_SECONDS := 10.0
const AUTOLOAD_PATH := "/root/FoundryTelemetry"

## Player-facing text. Each game's string table translates these keys (tools/sync_foundry_telemetry.py
## merges i18n/strings.json into it); Godot's auto-translation shows the player's language.
const SWITCH_LABEL := "Share anonymous usage statistics"
const SWITCH_DESCRIPTION := "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device."
const SWITCH_NAME := "TelemetryShareToggle"
const PRIVACY_LABEL := "Privacy policy"
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const PRIVACY_NAME := "PrivacyButton"
const PRIVACY_GROUP := "FoundryPrivacyLink"
const PRIVACY_MIN_HEIGHT := 48.0
## The parlor-kit display switch the telemetry switch follows (shared/parlor-kit/display.gd).
const ANCHOR_NAME := "DisplayHighContrastToggle"

## Opens a web address in the player's browser. Tests replace it to capture the address.
var open_url: Callable = _open_in_browser
var core: RefCounted = null
var _store: RefCounted = null
var _http: HTTPRequest = null
var _flush_timer: Timer = null
var _heartbeat_timer: Timer = null
var _app_active := true
var _sealing := false
var _flight: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_store = Store.new()
	core = Core.new(load_config(), _store)
	get_tree().node_added.connect(_on_node_added)
	if not core.available():
		return
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SECONDS
	_http.use_threads = true
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)
	_flush_timer = Timer.new()
	_flush_timer.one_shot = true
	_flush_timer.timeout.connect(_flush)
	add_child(_flush_timer)
	_heartbeat_timer = Timer.new()
	_heartbeat_timer.wait_time = HEARTBEAT_SECONDS
	_heartbeat_timer.timeout.connect(_on_heartbeat)
	add_child(_heartbeat_timer)
	if core.consent():
		_enter_foreground()


# ---- game-facing API -------------------------------------------------------------------------

func available() -> bool:
	return core != null and core.available()


func consent() -> bool:
	return core != null and core.consent()


func set_consent(on: bool) -> void:
	if not available():
		return
	if on:
		core.set_consent(true)
		_enter_foreground()
	else:
		_flush_timer.stop()
		_heartbeat_timer.stop()
		if not _flight.is_empty():
			_http.cancel_request() # the late response is never applied
		_flight = {}
		core.set_consent(false) # rewrites the file with the opt-out only: no id, no events
		_store.wipe_temp()
	_sync_switches()


func track(event_name: String, props: Dictionary = {}) -> void:
	if consent() and core.track(event_name, props):
		_schedule()


func allow_events(names: Array) -> void:
	if core != null:
		core.allow_events(names)


func pending() -> int:
	return core.pending() if core != null else 0


## For an explicit privacy action only (for example "show my telemetry id"). Never log it.
func install_id_for_privacy() -> String:
	return core.install_id_for_privacy() if core != null else ""


# ---- Settings switch -------------------------------------------------------------------------

## The running autoload, or null (not registered, or a test without it).
static func instance() -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var root := (loop as SceneTree).root
		if root != null and root.is_inside_tree():
			return root.get_node_or_null(AUTOLOAD_PATH)
	return null


## Adds the switch right after `anchor`, copying its look, and the privacy link under it.
## Returns the switch, or null without config (the privacy link is added either way).
static func switch_after(anchor: BaseButton) -> BaseButton:
	var t := instance()
	if t == null:
		return null
	var button: BaseButton = t.attach_switch(anchor)
	t.link_later(button if button != null else anchor)
	return button


## Adds a plain switch at the end of `parent`, and the privacy link under it when `parent` is a
## container. Returns the switch, or null without config.
static func switch_in(parent: Node) -> BaseButton:
	var t := instance()
	if t == null:
		return null
	var last: Control = null
	if is_instance_valid(parent) and parent is Container and parent.get_child_count() > 0:
		last = parent.get_child(-1) as Control
	var button: BaseButton = t.add_switch(parent)
	if parent is Container:
		t.link_later(button if button != null else last)
	return button


## Adds the privacy link as the last child of `parent`, for a game that places its controls by hand or
## wants the link on another sheet than its settings. Call it before the settings appear.
static func privacy_link_in(parent: Node) -> Button:
	var t := instance()
	if t == null or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null(PRIVACY_NAME) as Button
	if existing != null and not existing.is_queued_for_deletion():
		return existing
	var link: Button = t.make_privacy_link()
	link.remove_from_group(PRIVACY_GROUP) # the game chose this place: the kit adds no second link
	parent.add_child(link)
	return link


func attach_switch(anchor: BaseButton) -> BaseButton:
	if not available() or not is_instance_valid(anchor) or anchor.get_parent() == null:
		return null
	var parent := anchor.get_parent()
	var existing := parent.get_node_or_null(SWITCH_NAME) as BaseButton
	if existing != null:
		return existing
	var button: BaseButton
	if anchor is CheckButton or anchor is CheckBox:
		button = anchor.duplicate(0) as BaseButton
		for connection in button.toggled.get_connections():
			button.toggled.disconnect(connection["callable"])
		for connection in button.pressed.get_connections():
			button.pressed.disconnect(connection["callable"])
	else:
		# A plain button shows its state only in its own text or colour. The switch label is
		# fixed, so it gets a real switch that shows on/off, dressed in the anchor's look.
		button = CheckButton.new()
		_copy_look(anchor, button)
	_dress(button)
	if parent is BoxContainer and not (parent as BoxContainer).vertical and button is Button:
		# In a row a wrapping label has no width to wrap into and grows very tall: keep one line.
		(button as Button).autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(button)
	parent.move_child(button, anchor.get_index() + 1)
	return button


func add_switch(parent: Node) -> BaseButton:
	if not available() or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null(SWITCH_NAME) as BaseButton
	if existing != null:
		return existing
	var button := CheckButton.new()
	_dress(button)
	parent.add_child(button)
	return button


const _LOOK_COLORS := [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color",
	&"font_focus_color", &"font_outline_color"]
const _LOOK_BOXES := [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]


static func _copy_look(from: Control, to: Control) -> void:
	if from.has_theme_font_override(&"font"):
		to.add_theme_font_override(&"font", from.get_theme_font(&"font"))
	if from.has_theme_font_size_override(&"font_size"):
		to.add_theme_font_size_override(&"font_size", from.get_theme_font_size(&"font_size"))
	for item in _LOOK_COLORS:
		if from.has_theme_color_override(item):
			to.add_theme_color_override(item, from.get_theme_color(item))
	for item in _LOOK_BOXES:
		if from.has_theme_stylebox_override(item):
			to.add_theme_stylebox_override(item, from.get_theme_stylebox(item))
	to.theme = from.theme
	to.size_flags_horizontal = from.size_flags_horizontal
	to.custom_minimum_size = from.custom_minimum_size
	to.focus_mode = from.focus_mode


func _dress(button: BaseButton) -> void:
	button.name = SWITCH_NAME
	button.toggle_mode = true
	button.text = SWITCH_LABEL
	if button is Button:
		# The label is longer than most settings labels: wrap it instead of widening the column.
		(button as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(button as Button).clip_text = false
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	button.accessibility_name = SWITCH_LABEL
	button.accessibility_description = SWITCH_DESCRIPTION
	button.tooltip_text = ""
	button.set_pressed_no_signal(consent())
	button.add_to_group(SWITCH_NAME)
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS # some games switch it off at the root
	button.toggled.connect(set_consent)


# ---- Privacy policy link ---------------------------------------------------------------------

## Places the link once the game has finished building and styling the settings around `source`.
func link_later(source: Control) -> void:
	if source == null:
		return
	(func() -> void:
		(func() -> void:
			if is_instance_valid(source):
				_link_under(source)).call_deferred()).call_deferred()


## The link goes on its own line under `source`: a row, flow or grid is climbed to the column it is in.
func _link_under(source: Control) -> Button:
	if _game_has_own_link():
		return null
	var line: Node = source
	while line.get_parent() != null and not _is_column(line.get_parent()):
		line = line.get_parent()
	var column := line.get_parent()
	if column == null:
		return null
	var existing := column.get_node_or_null(PRIVACY_NAME) as Button
	if existing != null and not existing.is_queued_for_deletion():
		return existing
	var link := make_privacy_link()
	_follow_look(link, _text_control_in(source))
	column.add_child(link)
	column.move_child(link, line.get_index() + 1)
	return link


## The control whose text the link should look like: `source`, or the last label or button inside it when
## it is a row. A container has no text colour of its own, so copying from one gives black.
static func _text_control_in(source: Control) -> Control:
	if source is BaseButton or source is Label:
		return source
	for type in ["Button", "Label"]:
		var inside := source.find_children("*", type, true, false)
		if not inside.is_empty():
			return inside[-1] as Control
	return source


static func _is_column(node: Node) -> bool:
	return node is VBoxContainer or (node is BoxContainer and (node as BoxContainer).vertical)


func _game_has_own_link() -> bool:
	for node in get_tree().root.find_children(PRIVACY_NAME, "BaseButton", true, false):
		if not node.is_in_group(PRIVACY_GROUP):
			return true
	return false


func make_privacy_link() -> Button:
	var link := Button.new()
	link.name = PRIVACY_NAME
	link.text = PRIVACY_LABEL
	link.accessibility_name = PRIVACY_LABEL
	link.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS # some games switch it off at the root
	link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	link.custom_minimum_size.y = PRIVACY_MIN_HEIGHT
	link.size_flags_horizontal = Control.SIZE_FILL
	link.focus_mode = Control.FOCUS_ALL
	link.add_to_group(PRIVACY_GROUP)
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 12.0
	room.content_margin_right = 12.0
	room.content_margin_top = 8.0
	room.content_margin_bottom = 8.0
	for item in _LOOK_BOXES:
		link.add_theme_stylebox_override(item, room)
	link.draw.connect(_draw_link_frame.bind(link))
	link.pressed.connect(func() -> void: open_url.call(PRIVACY_URL))
	return link


## An outline in the text's own colour, so it is as readable as the label on any background.
static func _draw_link_frame(link: Button) -> void:
	if not link.get_theme_stylebox(&"normal") is StyleBoxEmpty:
		return # the game gave the link its own button style
	var ink := link.get_theme_color(&"font_color")
	var active := link.is_hovered() or link.button_pressed or link.get_draw_mode() == BaseButton.DRAW_PRESSED
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(ink, 0.12 if active else 0.0)
	frame.border_color = ink
	frame.set_border_width_all(3 if link.has_focus() else 1)
	frame.set_corner_radius_all(8)
	link.draw_style_box(frame, Rect2(Vector2.ZERO, link.size))


## Same font, size and ink as the setting above it, also when the game changes them later. The
## parlor-kit display settings (_display_* marks) scale and recolour the link themselves.
static func _follow_look(link: Button, source: Control) -> void:
	_copy_ink(link, source)
	# A game with larger touch targets than ours keeps its own minimum.
	link.custom_minimum_size.y = maxf(PRIVACY_MIN_HEIGHT, source.custom_minimum_size.y)
	var kit_scaled := false
	for mark in [&"_display_px", &"_display_colors"]:
		if source.has_meta(mark):
			link.set_meta(mark, source.get_meta(mark))
			kit_scaled = true
	if kit_scaled:
		return
	source.theme_changed.connect(func() -> void:
		if is_instance_valid(link):
			_copy_ink(link, source))


static func _copy_ink(link: Button, source: Control) -> void:
	link.add_theme_font_override(&"font", source.get_theme_font(&"font"))
	link.add_theme_font_size_override(&"font_size", source.get_theme_font_size(&"font_size"))
	var ink := source.get_theme_color(&"font_color")
	for item in _LOOK_COLORS:
		if item != &"font_outline_color":
			link.add_theme_color_override(item, ink)


static func _open_in_browser(address: String) -> void:
	if DisplayServer.get_name() == "headless":
		return # a test run must not open the developer's browser
	var err := OS.shell_open(address)
	if err != OK:
		push_warning("Could not open %s (%d)" % [address, err])


func _sync_switches() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(SWITCH_NAME):
		(node as BaseButton).set_pressed_no_signal(consent())


func _on_node_added(node: Node) -> void:
	if node is BaseButton and node.name == ANCHOR_NAME:
		(func() -> void:
			if is_instance_valid(node) and node.is_inside_tree():
				var button := attach_switch(node as BaseButton)
				link_later(button if button != null else node as BaseButton)).call_deferred()


# ---- config ----------------------------------------------------------------------------------

## Reads res://telemetry.cfg ([telemetry] endpoint, key, kid, app, environment), written at build
## time by tools/telemetry_config.py and never committed. Debug builds also accept
## FOUNDRY_TELEMETRY_ENDPOINT / _KEY / _KID / _APP / _ENVIRONMENT from the environment.
static func load_config(path: String = CONFIG_PATH) -> Dictionary:
	var cfg := {}
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for k in ["endpoint", "key", "kid", "app", "environment"]:
			var v := str(file.get_value("telemetry", k, ""))
			if v != "":
				cfg[k] = v
	if OS.is_debug_build():
		for k in ["endpoint", "key", "kid", "app", "environment"]:
			var e := OS.get_environment("FOUNDRY_TELEMETRY_" + k.to_upper())
			if e != "":
				cfg[k] = e
	if not cfg.has("environment"):
		cfg["environment"] = "development" if (OS.is_debug_build() or OS.has_feature("editor")) else "production"
	cfg.merge(runtime_metadata(), false)
	return cfg


## Coarse, non-identifying facts: platform family, OS major.minor, device class, locale, app version.
static func runtime_metadata() -> Dictionary:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return {
		"platform": platform_for(OS.get_name()),
		"os": os_short(OS.get_version()),
		"device": "web" if OS.has_feature("web") else ("mobile" if OS.has_feature("mobile") else "desktop"),
		"locale": OS.get_locale().replace("_", "-"),
		"version": version if version != "" else "unknown",
	}


static func platform_for(os_name: String) -> String:
	match os_name:
		"iOS":
			return "ios"
		"Android":
			return "android"
		"macOS":
			return "macos"
		"Windows", "UWP":
			return "windows"
		"Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD":
			return "linux"
		"Web":
			return "web"
	return "other"


static func os_short(version: String) -> String:
	var parts := version.strip_edges().split(" ")[0].split(".")
	var out := parts[0] if parts.size() > 0 else ""
	if parts.size() > 1:
		out += "." + parts[1]
	var re := RegEx.new()
	re.compile("[^A-Za-z0-9_.-]")
	out = re.sub(out, "_", true)
	return out if out != "" else "unknown"


# ---- lifecycle -------------------------------------------------------------------------------

func _notification(what: int) -> void:
	if core == null or not core.available():
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_enter_foreground()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			_enter_background()


func _enter_foreground() -> void:
	_app_active = true
	if not consent():
		return
	core.foreground()
	_heartbeat_timer.start()
	_schedule()


func _enter_background() -> void:
	_app_active = false
	if not consent():
		return
	core.background()
	_heartbeat_timer.stop()
	_schedule()


func _on_heartbeat() -> void:
	core.heartbeat()
	_schedule()


# ---- sending (never blocks the game) ---------------------------------------------------------

func _schedule() -> void:
	if not available() or _flush_timer == null:
		return
	var delay: int = core.next_delay_ms()
	if delay < 0:
		_flush_timer.stop()
	else:
		_flush_timer.start(maxf(0.05, delay / 1000.0))


func _flush() -> void:
	if _sealing or not _flight.is_empty() or not consent():
		return
	var batch: Dictionary = core.prepare_batch()
	if batch.is_empty():
		_schedule()
		return
	_sealing = true
	WorkerThreadPool.add_task(_seal_task.bind(batch), false, "telemetry seal")


func _seal_task(batch: Dictionary) -> void:
	var body: String = core.seal_batch(batch) # pure: AES-GCM over a few KiB, off the main thread
	call_deferred("_sealed", batch, body)


func _sealed(batch: Dictionary, body: String) -> void:
	_sealing = false
	if body.is_empty() or not consent() or int(batch["generation"]) != core.generation():
		core.abort_flight(batch)
		_schedule()
		return
	var headers := PackedStringArray(["content-type: application/json"])
	var err := _http.request(core.endpoint_url(), headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		core.abort_flight(batch)
		_schedule()
		return
	_flight = batch


func _on_request_completed(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var batch := _flight
	_flight = {}
	if batch.is_empty():
		return
	var status := code if result == HTTPRequest.RESULT_SUCCESS else 0
	var retry_after := ""
	for h in headers:
		if h.to_lower().begins_with("retry-after:"):
			retry_after = h.substr(12).strip_edges()
	core.finish_flight(batch, status, retry_after, body.get_string_from_utf8())
	_schedule()
