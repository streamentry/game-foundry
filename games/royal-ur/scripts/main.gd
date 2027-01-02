extends Control
## Royal Game of Ur: Open Dice. This file starts the game and owns what is not the turn: the
## settings and language, the sheets laid over the table, Android's back button, the review
## request after a finished game and the usage statistics. The turn itself is flow.gd's and the
## play screen is play_screen.gd's.

## The build number, as the stores and the review gate count it.
const RELEASE := 1

const Flow = preload("res://scripts/flow.gd")
const PlayScreen = preload("res://scripts/play_screen.gd")
const Coach = preload("res://scripts/coach.gd")
const Qa = preload("res://scripts/qa_states.gd")
const Ledger = preload("res://scripts/ledger.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const SHEETS := {
	"home": preload("res://scripts/home_sheet.gd"),
	"settings": preload("res://scripts/settings_sheet.gd"),
	"language": preload("res://scripts/language_sheet.gd"),
	"help": preload("res://scripts/help_sheet.gd"),
	"about": preload("res://scripts/dice_sheet.gd"),
	"record": preload("res://scripts/record_sheet.gd"),
	"end": preload("res://scripts/end_sheet.gd"),
}
## Where a sheet's close button leads; any other sheet closes to the table.
const PARENT := {"settings": "home", "record": "home", "about": "home", "language": "settings"}

var data: Dictionary = {}
var flow: Flow
## Everything read or touched on the table sits inside this, inset by the safe area.
var frame: Control
var screen: PlayScreen
var sheet: Control = null
var sheet_kind := ""
## Swallows touches for a moment after the screen changed: briefly after a new screen, longer
## after one's own throw, choice or move (a slow double tap), longest after a win.
var shield: Control
var shield_s := 0.25
var shield_own_s := 0.45
var shield_win_s := 1.0
## Opens a web address; tests replace it so that no browser opens.
var open_url: Callable = func(url: String) -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_open(url)
## Leaves the game; tests replace it, so that no test really quits.
var quit_app: Callable
## The process frame of the last Back press.
var _back_frame := -9
## Puts text on the clipboard; tests replace it.
var copy_text: Callable = func(text: String) -> void: DisplayServer.clipboard_set(text)
var review: ReviewBridge = ReviewBridge.new()
## Seconds the end of a game is looked at before its sheet opens, and before a review is asked.
const END_WAIT := 1.4
const REVIEW_WAIT := 1.6

var _shield_left := 0.0
var _end_wait := -1.0
var _review_wait := -1.0
## A finished game whose summary has not been shown yet.
var _review_due := false
var _layers: Control


func _ready() -> void:
	quit_app = get_tree().quit
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Display.load_settings()
	Feedback.load_settings()
	data = Ledger.load_data()
	_apply_preferences()
	_apply_language()
	get_tree().node_added.connect(_on_node_added)
	flow = Flow.new()
	flow.name = "Flow"
	flow.data = data
	add_child(flow)
	flow.finished.connect(_on_finished)
	review.load_state()
	_build()
	# Not SafeArea.attach: a new language builds a new frame, and the kit's connection would
	# outlive the old one.
	get_viewport().size_changed.connect(_inset)
	Display.apply(self)
	if flow.has_game():
		flow.resume()
		if flow.winner() >= 0:
			open_sheet("end")
	else:
		new_game()


## Display settings, sound and haptics as this game's save holds them.
func _apply_preferences() -> void:
	var s: Dictionary = data["settings"]
	Feedback.set_sound(bool(s.get("sound", true)))
	Feedback.set_haptics(bool(s.get("haptics", true)))
	Display.large_text = bool(s.get("larger_text", false))
	Display.high_contrast = bool(s.get("high_contrast", false))
	Display.save_settings()


func _apply_language() -> void:
	I18n.apply(str(data["settings"].get("language", "")))
	# A language without a table, or whose letters this device cannot draw, shows English;
	# the saved choice stays.
	if not TranslationServer.get_locale() in TranslationServer.get_loaded_locales() or not P.relink_fonts():
		TranslationServer.set_locale("en")
		P.relink_fonts()


## Larger text and High contrast for controls added later. The callback keeps the node's id, not
## the node, because sheets are rebuilt and freed.
func _on_node_added(node: Node) -> void:
	if not (node is Control) or not Display._is_text(node) or not is_ancestor_of(node):
		return
	var id := node.get_instance_id()
	(func() -> void:
		var c := instance_from_id(id) as Control
		if c != null and c.is_inside_tree() and not c.is_queued_for_deletion():
			Display._apply_one(c)).call_deferred()


func _build() -> void:
	var table := ColorRect.new()
	table.name = "TableTop"
	table.color = P.TABLE
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)
	var grain := Look.texture_layer(self, Look.grain(Color("#8D93B5"), 0.05, 128, 2600))
	grain.name = "Grain"
	# Everything read or touched stays inside the safe area; the table runs to the edges.
	frame = Control.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	SafeArea.apply(frame)
	screen = PlayScreen.new()
	screen.name = "PlayScreen"
	screen.flow = flow
	frame.add_child(screen)
	screen.home_pressed.connect(open_sheet.bind("home"))
	screen.help_pressed.connect(open_sheet.bind("help"))
	screen.shifted.connect(func(own: bool) -> void: hush(shield_own_s if own else shield_s))
	screen.summary_pressed.connect(open_sheet.bind("end"))
	screen.coach_done.connect(_coach_done)
	screen.restyled.connect(func(c: Control) -> void: Display._apply_one(c))
	screen.hinted.connect(func() -> void: _track("hint_used", {"level": _level_number()}))
	_layers = Control.new()
	_layers.name = "Sheets"
	_layers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layers)
	shield = Control.new()
	shield.name = "Shield"
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.visible = false
	add_child(shield)


func _inset() -> void:
	SafeArea.apply(frame)


## Throws the screen away and builds it again, for a new language.
func _rebuild() -> void:
	var kind := sheet_kind
	_drop_sheet()
	for child in get_children():
		if child != flow:
			remove_child(child)
			child.queue_free()
	for connection in flow.changed.get_connections() + flow.thrown.get_connections() + flow.moved.get_connections():
		(connection["signal"] as Signal).disconnect(connection["callable"])
	_build()
	screen.render()
	if kind != "":
		open_sheet(kind)


# --- presses --------------------------------------------------------------------------------

## Presses are ignored for a moment, so that the second half of a double tap does nothing.
## A longer wait already running is never cut short.
func hush(seconds: float = shield_s) -> void:
	if shield == null or seconds <= 0.0:
		return
	_shield_left = maxf(_shield_left, seconds)
	shield.visible = true


func _process(delta: float) -> void:
	if _shield_left > 0.0:
		_shield_left -= delta
		if _shield_left <= 0.0:
			shield.visible = false
	if _end_wait >= 0.0:
		_end_wait -= delta
		if _end_wait < 0.0:
			if sheet == null:
				open_sheet("end")
			else:
				# Something else is open: the summary follows when it closes.
				_end_wait = 0.0
	if _review_wait >= 0.0:
		_review_wait -= delta
		# Only with the finished game saved and its summary still on screen.
		if _review_wait < 0.0 and sheet_kind == "end":
			review.maybe_request_review(RELEASE, true)


# --- sheets ---------------------------------------------------------------------------------

func open_sheet(kind: String) -> void:
	if not SHEETS.has(kind):
		return
	_drop_sheet()
	flow.held = true
	var next: Control = SHEETS[kind].new(self)
	next.name = "Sheet"
	sheet = next
	sheet_kind = kind
	next.closed.connect(close_sheet)
	next.shown.connect(func() -> void: hush())
	_layers.add_child(next)
	if kind == "end" and _review_due:
		_review_due = false
		_review_wait = REVIEW_WAIT * flow.pace


func _drop_sheet() -> void:
	if sheet != null:
		_layers.remove_child(sheet)
		sheet.queue_free()
	sheet = null
	sheet_kind = ""


## The close button and the back button: to the sheet above, or to the table.
func close_sheet() -> void:
	var up := str(PARENT.get(sheet_kind, ""))
	if up != "":
		open_sheet(up)
		return
	var was := sheet_kind
	_drop_sheet()
	flow.held = false
	screen.render()
	hush()
	if was == "help":
		screen.help_btn.grab_focus()


# --- the game -------------------------------------------------------------------------------

func game_in_progress() -> bool:
	return flow.has_game() and flow.winner() < 0 and not (flow.state()["history"] as Array).is_empty()


## A new game from the Home sheet's saved choices.
func new_game() -> void:
	_drop_sheet()
	flow.held = false
	_end_wait = -1.0
	_review_wait = -1.0
	_review_due = false
	screen.board.settle()
	screen.dice.clear()
	flow.start(data["setup"])
	screen.render()
	hush()
	_track("level_start", {"level": _level_number()})


func safe_middle_on() -> bool:
	if flow.has_game():
		return bool(flow.state()["options"]["safe_middle"])
	return bool(data["setup"]["safe_middle"])


func last_hint() -> Dictionary:
	return flow.last_hint


## 1..3 for the computer players, 0 for two people.
func _level_number() -> int:
	return flow.level() + 1 if flow.has_game() else int(data["setup"]["level"]) + 1


## A game has just been won: count it, and open the summary after a moment.
func _on_finished() -> void:
	var props := {"level": _level_number()}
	if flow.level() >= 0:
		props["result"] = "win" if flow.winner() == 0 else "loss"
	_track("level_complete", props)
	# Presses wait: a second tap on the move that won must not skip past the result.
	hush(shield_win_s)
	if not flow.saving:
		return
	# A fanfare is for someone at the table winning, not for the computer.
	Feedback.play("page" if flow.level() >= 0 and flow.winner() == 1 else "solve", self)
	review.record_completion(maxi(int(data["completed"]), review.completions() + 1))
	_review_due = true
	_end_wait = END_WAIT * flow.pace


func _coach_done(skipped: bool) -> void:
	Coach.finish(data)
	if not skipped:
		_track("tutorial_complete", {})
	save_data()
	screen.render()


# --- settings -------------------------------------------------------------------------------

func save_data() -> void:
	flow.save()


func set_setting(key: String, on: bool) -> void:
	data["settings"][key] = on
	match key:
		"sound":
			Feedback.set_sound(on)
		"haptics":
			Feedback.set_haptics(on)
		"larger_text":
			Display.large_text = on
			Display.save_settings()
			Display.apply(self)
		"high_contrast":
			Display.high_contrast = on
			Display.save_settings()
			Display.apply(self)
		"reduce_motion":
			if on:
				screen.board.settle()
	save_data()
	screen.render()


func set_language(code: String) -> void:
	data["settings"]["language"] = code if I18n.is_known(code) else ""
	save_data()
	_apply_language()
	_rebuild()


# --- leaving --------------------------------------------------------------------------------

func _notification(what: int) -> void:
	if flow == null:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			flow.save()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android 16 reports one Back press twice within a frame: the second report is the
			# same press, and must not close a second thing or leave the game.
			var again := Engine.get_process_frames() - _back_frame <= 1
			_back_frame = Engine.get_process_frames()
			if not again:
				go_back()


## Android's back button closes what is open, to the sheet above or to the table; on the table
## it saves and leaves.
func go_back() -> void:
	if sheet != null:
		close_sheet()
	else:
		flow.save()
		quit_app.call()


func _track(event: String, props: Dictionary) -> void:
	var t := get_node_or_null("/root/FoundryTelemetry")
	if t != null:
		t.track(event, props)


# --- captures and tests ---------------------------------------------------------------------

## Puts the game in a named state for tools/qa_shot.gd and the screen tests. Nothing is saved.
func qa_mode(mode: String) -> void:
	Qa.enter(self, mode)
