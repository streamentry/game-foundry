extends Control
## Persimmon Go: state, saving and the play screen's glue. Rules in rules.gd, the computer in
## ai.gd (on a thread, see computer.gd), the game in game_flow.gd, the count in count_flow.gd,
## small positions in position_play.gd, the screen in screen.gd, the look in board.gd and
## tray.gd, sheets in sheets.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const GameFlow = preload("res://scripts/game_flow.gd")
const CountFlow = preload("res://scripts/count_flow.gd")
const PositionPlay = preload("res://scripts/position_play.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const SHEET_DELAY_S := 0.4  # the last stones are seen before the result sheet covers the board

var data: Dictionary = {}  # saved settings, the current game and records, see save.gd
var st: Dictionary = {}  # the state on the board: a game, or the open small position
var me := 0  # the side you play: 0 black, 1 white
var pos_index := -1  # the small position open, or -1 in a game
var position_solved := false
var ghost := -1  # the point with the ghost stone, or -1
var hint_point := -1
var hint_h: Dictionary = {}
var hint_why := ""
var warn := ""  # why the last tap was refused; cleared by the next legal action
var note := ""  # what just happened (the computer's take, the reply to a wrong move)
var busy := ""  # "", "think" (the computer is choosing), "show" (its move is being shown)
var epoch := 0  # raised when the game is replaced, so a waiting answer is dropped
var instant := false  # no animation waits (headless tests and captures)
var using_keys := false
var result_waiting := false
var dead: Array = []  # the count's proposal: stones taken off
var owners: Array = []  # the count's owners of each point, empty when not counting
var score_t := 1.0  # how far the count's numbers have risen, 0..1
var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var board
var tray
var sheets: Sheets
var flow: GameFlow
var count: CountFlow
var pos_play: PositionPlay
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_label: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var mid_btn: Button
var last_btn: Button
var nell_btn: Button
var quit_app: Callable  # replaced by tests, so no test really quits

var one_tap: bool:
	get:
		return bool(data["one_tap"])

var show_breaths: bool:
	get:
		return bool(data["breaths"])

var counted: bool:
	get:
		return bool(data["counted"]) and not in_position()  # a small position is never a counted game


func _ready() -> void:
	flow = GameFlow.new(self)
	count = CountFlow.new(self)
	pos_play = PositionPlay.new(self)
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	_adopt(Save.read())
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_resume()


func _exit_tree() -> void:
	new_epoch()


func _process(_delta: float) -> void:
	# The window can settle to its real size after the page was built: fit again when it changes.
	# Every frame: the window and the page's heights can change without a signal, and a board
	# minimum that has not changed costs no layout.
	_fit_page()
	if count != null and count.running and board != null:
		count.progress(board.fill_t if board.fill_t >= 0.0 else 1.0)
		tray.refresh(pal)


## Takes over saved data (at launch, or from a restored backup) and shows its game.
func _adopt(d: Dictionary) -> void:
	data = d
	new_epoch()
	count.reset()
	result_waiting = false
	motion.reduced_motion = bool(data["reduced_motion"])
	me = int(data["me"])
	_load_current()
	rebuild()


## The state on the board, from the saved log: a game, or the small position.
func _load_current() -> void:
	clear_marks()
	if data["mode"] == "position":
		pos_index = int(data["pos"])
		st = PositionPlay.state_of(pos_index, data["pos_log"])
	else:
		pos_index = -1
		st = R.replay(int(data["head"]), data["log"])
		if st.is_empty():
			st = R.new_game(int(data["head"]))
	position_solved = pos_index >= 0 and Problems.status(pos_index, st) == "solved"
	owners = []
	dead = (data["dead"] as Array).duplicate() if pos_index < 0 and st["counting"] else []


func _resume() -> void:
	if in_position():
		render()
		return
	if st["counting"] and not counted and not bool(data["proposed"]):
		count.begin()  # the app was closed before the proposal was ready
		return
	if st["counting"]:
		count.resumed()
		if counted:
			sheets.show_result.call_deferred()
		return
	if computers_turn():
		flow.start_computer()
	render()


func persist() -> void:
	if in_position():
		data["pos"] = pos_index
		data["pos_log"] = (st["log"] as Array).duplicate()
	else:
		data["log"] = (st["log"] as Array).duplicate()
		data["dead"] = dead.duplicate() if st["counting"] else []
	data["me"] = me
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its game.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	_resume()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The game carries on.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	hint_point = -1
	hint_h = {}
	hint_why = ""
	warn = ""
	pal = Palette.tokens(str(data["look"]))
	var was_computing := busy == "show"
	if busy == "show":
		busy = ""
	count.cancel_fill()
	if board != null:
		board.stop()
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	SafeArea.attach(scroll)
	Display.apply(self)
	_fit_page()
	render()
	if was_computing:
		flow.played(epoch)


func _drop_children() -> void:
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls and those connections outlive them.
	var resized_signal := get_viewport().size_changed
	for conn in resized_signal.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if typeof(arg) != TYPE_OBJECT:
				continue
			if not is_instance_valid(arg) or (arg is Node and gone.any(func(g: Node) -> bool: return g == arg or g.is_ancestor_of(arg))):
				resized_signal.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render()


func _fit_page() -> void:
	if scroll != null and margin != null:
		Fit.apply(self)
		scroll.queue_sort.call_deferred()


# ── who is who ──────────────────────────────────────────────────────────────
func opponent() -> String:
	if in_position():
		return I18n.t("White")
	if data["two"]:
		return I18n.t("the other player")
	return Palette.NAMES[str(data["level"])]


func side_name(side: int) -> String:
	if data["two"] and not in_position():
		return I18n.t("Black") if side == 0 else I18n.t("White")
	return I18n.t("You") if side == my_side() else opponent()


## Your colour: black in every small position, whatever you play in the game.
func my_side() -> int:
	return 0 if in_position() else me


func stone_name(side: int) -> String:
	return I18n.t("black stone") if side == 0 else I18n.t("white stone")


func in_position() -> bool:
	return pos_index >= 0 and data["mode"] == "position"


func counting_now() -> bool:
	return bool(st.get("counting", false)) and not counted


func computer_thinking() -> bool:
	return busy == "think"


func computer_passed() -> bool:
	if data["two"] or in_position() or counted or st["counting"] or st["log"].is_empty():
		return false
	return int(st["log"][-1]) == R.PASS and int(st["turn"]) == me


func computers_turn() -> bool:
	return not data["two"] and not in_position() and not counted and not st["counting"] and int(st["turn"]) != me


func my_turn() -> bool:
	return busy == "" and not computers_turn() and not counted and not st["counting"] and not in_position()


func can_place() -> bool:
	return busy == "" and not counted and not st["counting"] and not computers_turn()


func can_undo() -> bool:
	if busy != "" or count.running or counted or st["log"].is_empty():
		return false
	return in_position() or flow.undo_keeps() >= 0


func show_score() -> bool:
	return counting_now() or counted


func winner() -> int:
	return int(count.summary()["winner"])


## The number on a bowl: its captures, or the score while counting.
func bowl_number(side: int) -> String:
	if show_score():
		var t := count.shown_total(side)
		return I18n.one_decimal(t) if fmod(t, 1.0) != 0.0 else "%d" % int(t)
	return str(int(st["caps"][side]))


func bowl_name(side: int) -> String:
	if show_score():
		return I18n.t("%s score") % side_name(side)
	return I18n.t("%s has taken %d stones.") % [side_name(side), int(st["caps"][side])]


func first_steps_done() -> int:
	var n := 0
	for i in Problems.count():
		if Problems.chapter_of(i) == 0 and i in data["solved"]:
			n += 1
	return n


# ── your taps ───────────────────────────────────────────────────────────────
## Every tap on the board either does something or says why not.
func tap_point(p: int) -> void:
	if counted:
		refuse(I18n.t("This game is counted. Play again from the menu."))
		return
	if count.running:
		count.skip()
		return
	if busy == "hint":
		refuse(I18n.t("Looking for a good move."))
		return
	if busy == "count":
		refuse(I18n.t("Looking for stones that cannot be saved."))
		return
	if counting_now():
		count.tap(p)
		return
	if busy != "":
		refuse(I18n.t("The last move is being shown.") if busy == "show" else I18n.t("Wait: %s is thinking.") % opponent())
		return
	if computers_turn():
		refuse(I18n.t("Wait: %s is thinking.") % opponent())
		return
	flow.tap(p)


func drag_point(p: int) -> void:
	if count.running or counting_now() or counted:
		return
	flow.drag(p)


## A stone is placed on p (already checked by tap_point): by the game, or by the position.
func commit(p: int) -> void:
	if in_position():
		pos_play.commit(p)
	else:
		flow.place(p)


## The computer's answer, from the thread (see computer.gd).
func computer_answered(mine: int, code: int) -> void:
	flow.answered(mine, code)


func refuse(text: String) -> void:
	warn = text
	Feedback.play("error", self)
	render()


func clear_marks() -> void:
	ghost = -1
	hint_point = -1
	hint_h = {}
	hint_why = ""
	warn = ""
	note = ""


## Every change of the game ends here: saved, shown, and the computer is asked if it is its turn.
func after_change() -> void:
	persist()
	render()
	if computers_turn():
		flow.start_computer()


## The result sheet was closed and nothing is happening: the one pause where the system review
## request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, counted and busy == "")


## Stops the computer's thread and any shown move; answers that arrive later are dropped.
func new_epoch() -> void:
	epoch += 1
	if flow != null:
		flow.computer.stop()
	if count != null:
		count.stop()
	if board != null:
		board.stop()
	busy = ""


# ── buttons ─────────────────────────────────────────────────────────────────
func on_undo() -> void:
	if in_position():
		pos_play.undo()
	else:
		flow.undo()


func on_mid() -> void:
	if counting_now():
		play_on()
	elif in_position():
		pos_play.hint()
	else:
		flow.hint()


func on_last() -> void:
	if counting_now():
		if busy == "" and not count.running:
			count.count_now(_count_done)
	elif counted:
		sheets.show_result()
	elif in_position():
		_next_position()
	else:
		flow.pass_turn()


## "Play on": back to the board after the two passes, with the same side to move.
func play_on() -> void:
	if not counting_now() or count.running or busy != "":
		return
	st = R.play(st, R.PLAY_ON)
	dead = []
	owners = []
	clear_marks()
	after_change()


## The count is done: the game is over and counted, and the result sheet comes up.
func _count_done() -> void:
	data["counted"] = true
	var s: Dictionary = count.summary()
	data["finished"] = int(data["finished"]) + 1
	if data["two"]:
		data["two_played"] = int(data["two_played"]) + 1
	else:
		var r: Dictionary = (data["records"] as Dictionary).get(str(data["level"]), {"played": 0, "won": 0}).duplicate()
		r["played"] = int(r["played"]) + 1
		r["won"] = int(r["won"]) + (1 if int(s["winner"]) == me else 0)
		(data["records"] as Dictionary)[str(data["level"])] = r
	review.record_completion(int(data["finished"]))
	clear_marks()
	persist()
	render()
	if instant or motion.reduced_motion:
		_show_result.call_deferred(epoch)
	else:
		get_tree().create_timer(SHEET_DELAY_S).timeout.connect(_show_result.bind(epoch))


func _show_result(mine: int) -> void:
	if mine != epoch or not is_inside_tree():
		return
	result_waiting = sheet_layer.get_child_count() > 0
	if not result_waiting:
		sheets.show_result()


func celebrate() -> void:
	motion.celebrate(fx_layer, board.get_global_rect().get_center(), [pal["leaf"], pal["breath"], pal["lacquer"]])


# ── starting ────────────────────────────────────────────────────────────────
## A new game with the current settings. Colours follow the head start: with one, you keep black.
func new_game(keep_menu: bool = false) -> void:
	if not keep_menu and sheet_layer.get_child_count() > 0:
		sheets.close_sheets()
		menu_btn.grab_focus(not using_keys)
	new_epoch()
	count.reset()
	var had_game := not (data["log"] as Array).is_empty() or counted
	var head := int(data["head"])
	if head > 0:
		me = 0
	elif had_game:
		me = 1 - me
	data["game_no"] = int(data["game_no"]) + 1
	data["mode"] = "game"
	data["counted"] = false
	data["log"] = []
	data["dead"] = []
	result_waiting = false
	st = R.new_game(head)
	pos_index = -1
	position_solved = false
	clear_marks()
	persist()
	Feedback.play("page", self)
	render()
	if computers_turn():
		flow.start_computer()


## Changes who you play or a rule, and starts again. A game in play is not thrown away without
## asking; `refocus` is the menu control to show again if that question is kept.
func set_up(changes: Dictionary, sure: bool = false, refocus: String = "", keep_menu: bool = false) -> void:
	if not changes.is_empty() and changes.keys().all(func(k: String) -> bool: return data[k] == changes[k]):
		sheets.close_and_return()
		return
	if in_play() and not sure:
		sheets.confirm_restart(changes, refocus)
		return
	for k in changes:
		data[k] = changes[k]
	new_game(keep_menu and not in_play())


## A game with moves that is not counted yet: changing it asks first.
func in_play() -> bool:
	return not bool(data["counted"]) and not (data["log"] as Array).is_empty()


## The leaf button of the small positions: back to a game in progress, or a first game with Nell.
func play_nell() -> void:
	if not in_play():
		data["level"] = "gentle"
		data["two"] = false
		new_game()
		return
	new_epoch()
	data["mode"] = "game"
	_load_current()
	persist()
	_resume()


## The position opened from the shelf or the next one.
func open_position(i: int) -> void:
	sheets.close_sheets()
	pos_play.open(i)


func _next_position() -> void:
	var i: int = pos_play.next_unsolved(pos_index)
	if i < 0:
		note = I18n.t("All sixty are solved. Choose one from the shelf.")
		render()
		return
	pos_play.open(i)


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if board == null or tray == null or not is_inside_tree():
		return
	title_label.text = _title()
	Fit.fit_title(self, get_viewport_rect().size.x)
	tray.refresh(pal)
	board.refresh()
	_actions()
	nell_btn.visible = in_position() and (in_play() or first_steps_done() >= Palette.FIRST_STEPS_FOR_NELL)
	_label(nell_btn, I18n.t("Keep playing") if in_play() else I18n.t("Play Nell"))
	# A longer sentence or a new button changes the page's height: the board takes what is left.
	_fit_page()


func _title() -> String:
	if in_position():
		return I18n.t("%s %d") % [I18n.t(Problems.CHAPTERS[Problems.chapter_of(pos_index)]), PositionPlay.number_of(pos_index)]
	return "Persimmon Go"


func _actions() -> void:
	undo_btn.disabled = not can_undo()
	var quiet := busy != ""
	if counting_now():
		_label(undo_btn, I18n.t("Undo"))
		_label(mid_btn, I18n.t("Play on"))
		_label(last_btn, I18n.t("Count"))
		mid_btn.disabled = quiet or count.running
		last_btn.disabled = quiet or count.running
	elif counted:
		_label(undo_btn, I18n.t("Undo"))
		_label(mid_btn, I18n.t("Hint"))
		_label(last_btn, I18n.t("Result"))
		mid_btn.disabled = true
		last_btn.disabled = false
	elif in_position():
		_label(undo_btn, I18n.t("Undo"))
		_label(mid_btn, I18n.t("Hint"))
		_label(last_btn, I18n.t("Next"))
		mid_btn.disabled = position_solved
		last_btn.disabled = false
	else:
		_label(undo_btn, I18n.t("Undo"))
		_label(mid_btn, I18n.t("Hint"))
		_label(last_btn, I18n.t("Pass"))
		mid_btn.disabled = not my_turn()
		last_btn.disabled = not my_turn()
	# The one action of the moment is the filled leaf button.
	var primary_last := (counting_now() and not quiet) or (in_position() and position_solved)
	Screen.set_primary(self, last_btn, primary_last)


func _label(b: Button, text: String) -> void:
	b.text = text
	b.accessibility_name = text


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top first, then saves and leaves.
			if is_node_ready() and not sheets.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and Nudges.available():
				nudges.offer(st, bool(data["two"]), opponent(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_no: int) -> void:
	QaStage.reset(self, seed_no)


func qa_play(count_moves: int, level: String = "steady") -> void:
	QaStage.play(self, count_moves, level)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
