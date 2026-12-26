extends Control
## Millpond: flow, state and the play screen. Rules are in rules.gd, the computer in ai.gd,
## drawing in board.gd, sheets in sheets.gd, saved data in save.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Board = preload("res://scripts/board.gd")
const Plaque = preload("res://scripts/plaque.gd")
const Pond = preload("res://scripts/pond.gd")
const QaAutoplay = preload("res://scripts/qa_autoplay.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Fit = preload("res://scripts/fit.gd")
const ProblemPlay = preload("res://scripts/problem_play.gd")

const THINK_MIN := 0.45  # seconds the computer is seen to think, however fast it was
const RELEASE := 2  # raise with every store release (review request limit)
const SUBTITLE_MIN_HEIGHT := 640.0

var data: Dictionary = {}  # saved settings and records, see save.gd
var st: Dictionary = {}  # the current game, see rules.gd
var sel := -1  # the stone picked up, while moving
var busy := ""  # "", "think" (the computer is choosing), "show" (its turn is played back), "again"
var epoch := 0  # raised when the game is replaced, so a waiting answer is dropped
var took_note := false  # the computer closed a mill and took a stone on its last turn
var warn := ""
var hint_steps: Array = []
var hint_why := ""
var result_waiting := false  # the game ended while a sheet was open
var using_keys := false  # a keyboard or controller was used last, so focus should show
var why_text: String:
	get:
		return hint_why
var instant := false
var sharp_nodes := AI.SHARP_NODES  # QA hooks lower this so staged games are quick to set up

var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var search := AI.Search.new()
var thinker: Thread = null
var sheets: Sheets
var problems: ProblemPlay  # Mill problems, see problem_play.gd
var board: Board
var plaques: Array = []
var scroll: ScrollContainer
var court: VBoxContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label
var title_label: Label
var quit_app: Callable  # replaced by tests, so no test really quits
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var again_btn: Button


func _ready() -> void:
	problems = ProblemPlay.new(self)
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	review.load_state()
	_adopt(Save.read())
	if QaAutoplay.wanted() > 0:
		var auto := QaAutoplay.new()
		auto.host = self
		add_child(auto)
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_resume()


func _exit_tree() -> void:
	_stop_thinking()


## Takes over saved data (at launch, or from a restored backup) and shows its game.
func _adopt(d: Dictionary) -> void:
	data = d
	_new_epoch()
	result_waiting = false
	motion.reduced_motion = data["reduced_motion"]
	st = problems.current()
	_clear_marks()
	rebuild()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		using_keys = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		using_keys = false


func _resume() -> void:
	if problems.active():
		problems.resume()
		return
	if R.is_over(st):
		if data["counted"]:
			sheets.show_result.call_deferred()
		else:
			_finish()
	elif _computers_turn():
		_start_computer()


func persist() -> void:
	if problems.active():
		data["problem_log"] = st["log"].duplicate()
	else:
		data["log"] = st["log"].duplicate()
		data["first"] = st["first"]
		data["fly"] = st["fly"]
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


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
	I18n.apply(data["lang"])
	hint_steps = []
	hint_why = ""
	warn = ""
	pal = Palette.tokens(data["look"])
	# Dropping the board stops a playback, and with it the callback that ends the turn.
	var was_showing := busy == "show"
	if busy in ["show", "again"]:
		busy = ""
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_fit_page()
	render()
	if was_showing and not problems.active():  # a problem's answer is already in its state
		_computer_done(epoch)


func _drop_children() -> void:
	if board != null:
		board.stop()
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio" and not c is QaAutoplay:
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
	f_title = Look.font("res://fonts/Vollkorn-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Vollkorn-Variable.ttf", 700, {}, {"lnum": 1})
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func ghost(text: String, spoken: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(12, 6, 12, 6)
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(pal["panel"], 26, pal["soft"], 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(pal["ground"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(pal["reed"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(pal["ground"], 26, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(pal["ink"], 26), "ink": pal["ink"], "ink_disabled": Color(pal["soft"], 0.75)}, f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", pal["on_reed"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_reed"])
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = pal["ground"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var pond := Pond.new()
	pond.colour = pal["ripple"]
	pond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pond)
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, {"left": 4, "right": 4, "top": 8, "bottom": 10}[side])
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_plaques()
	court = VBoxContainer.new()  # the slate with its sentence right under it, in the middle of the page
	court.alignment = BoxContainer.ALIGNMENT_CENTER
	court.size_flags_vertical = Control.SIZE_EXPAND_FILL
	court.add_theme_constant_override("separation", 6)
	page.add_child(court)
	board = Board.new()
	board.setup(self)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.tapped.connect(tap_point)
	court.add_child(board)
	status = Look.label(court, "", f_ui_bold, 18, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 50
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_live = AccessibilityServer.LIVE_POLITE
	# A line that starts with a Latin name still reads from the right in Arabic and Hebrew.
	status.text_direction = Control.TEXT_DIRECTION_RTL if is_layout_rtl() else Control.TEXT_DIRECTION_LTR
	_build_actions()
	scroll.resized.connect(_fit_page)
	# Larger text or a longer language changes the page's own height, not the window's.
	page.resized.connect(func() -> void: _fit_page.call_deferred())
	fx_layer = _layer(90)
	sheet_layer = _layer(100)


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -4)
	row.add_child(titles)
	title_label = Look.label(titles, "Millpond", f_title, 28, pal["ink"])
	title_sub = Look.label(titles, "", f_ui, 16, pal["soft"], HORIZONTAL_ALIGNMENT_LEFT, false)
	title_sub.clip_text = true  # one line, whatever the language: its height never depends on its width
	title_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = ghost("?", tr("Help"), 52)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(help_btn, func() -> void: sheets.open_help())
	row.add_child(help_btn)
	menu_btn = ghost(tr("Menu"), tr("Menu"), 76)
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(menu_btn, func() -> void: sheets.open_menu())
	row.add_child(menu_btn)


func _build_plaques() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	plaques.clear()
	for side in 2:
		var p := Plaque.new()
		p.setup(self, side)
		row.add_child(p)
		plaques.append(p)


func _build_actions() -> void:
	# A flow, so long words with Larger text move to a second row instead of breaking.
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	page.add_child(row)
	undo_btn = ghost(tr("Undo"), tr("Undo"), 60)
	_on(undo_btn, undo)
	hint_btn = ghost(tr("Hint"), tr("Hint"), 60)
	_on(hint_btn, hint)
	again_btn = ghost(tr("Replay"), tr("Replay"), 60)
	again_btn.accessibility_description = tr("Shows the other side's last turn again, step by step.")
	_on(again_btn, problems.again)
	for b in [undo_btn, hint_btn, again_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


func _on(b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		motion.press(b)
		action.call())


func _layer(z: int) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	add_child(c)
	return c


func _resized() -> void:
	_fit_page()
	render()


func _fit_page() -> void:
	if scroll != null and margin != null:
		Fit.apply(self)
		margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)
		# After a shrink the scroll bar was judged against the old height and would keep its room.
		scroll.queue_sort.call_deferred()


# ── who is who ──────────────────────────────────────────────────────────────
func opponent() -> String:
	if problems.active():
		return tr("Dark")
	return Palette.NAMES[data["level"]]


func side_name(side: int) -> String:
	if data["two"]:
		return tr("Pale") if side == 0 else tr("Dark")
	return tr("You") if side == 0 else opponent()


func stone_name(side: int) -> String:
	if data["two"]:
		return tr("pale stone") if side == 0 else tr("dark stone")
	return tr("your pale stone") if side == 0 else tr("dark stone")


func phase_text(side: int) -> String:
	match R.phase(st, side):
		"place":
			return tr("%d to place") % st["hand"][side]
		"fly":
			return tr("Flying")
	return tr("Moving")


func _computers_turn() -> bool:
	if problems.active():
		return false
	return not data["two"] and st["turn"] == 1 and not R.is_over(st)


func my_turn() -> bool:
	if problems.active():
		return busy == "" and problems.phase_of() == "play"
	return busy == "" and not R.is_over(st) and not _computers_turn()


## A game a person has put a stone into and that is not over: replacing it asks first.
func in_play() -> bool:
	var g := problems.normal_state()
	return not R.is_over(g) and (0 in g["by"] or (data["two"] and not g["by"].is_empty()))


## The other side's last whole turn, kept on the board while you think:
## {"side": s, "steps": [step, optional take]}. Empty before it has played.
func trail() -> Dictionary:
	if st.is_empty() or st["log"].is_empty() or busy in ["think", "show"]:
		return {}
	# After the end: the turn that ended it. Otherwise: the side that is not to move.
	var who: int = st["by"][-1] if R.is_over(st) else 1 - int(st["turn"])
	var steps := R.last_turn(st, who)
	return {} if steps.is_empty() else {"side": who, "steps": steps}


func _clear_marks() -> void:
	sel = -1
	took_note = false
	warn = ""
	hint_steps = []
	hint_why = ""


func _new_epoch() -> void:
	epoch += 1
	_stop_thinking()
	if board != null:
		board.stop()
	busy = ""


# ── starting a game ─────────────────────────────────────────────────────────
## A new game with the current settings. The side that starts alternates.
func new_game(keep_menu: bool = false) -> void:
	problems.leave()
	if not keep_menu and sheet_layer.get_child_count() > 0:
		sheets.close_sheets()
		menu_btn.grab_focus(not using_keys)
	_new_epoch()
	result_waiting = false
	data["game_no"] = int(data["game_no"]) + 1
	data["first"] = 1 - int(data["first"]) if not st["log"].is_empty() else int(data["first"])
	data["counted"] = false
	st = R.new_game(data["first"], data["fly"])
	_clear_marks()
	Feedback.play("page", self)
	persist()
	render()
	if _computers_turn():
		_start_computer()


## Changes who you play or a rule, and starts again. A game in play is not thrown away
## without asking. `refocus` is the menu control to show again if that question is kept;
## `keep_menu` leaves the menu open when no game is lost.
func set_up(changes: Dictionary, sure: bool = false, refocus: String = "", keep_menu: bool = false) -> void:
	if not changes.is_empty() and changes.keys().all(func(k: String) -> bool: return data[k] == changes[k]):
		sheets.close_and_return()  # already chosen: keep the game
		return
	if in_play() and not sure:
		sheets.confirm_restart(changes, refocus)
		return
	problems.leave()  # before the rules change: its game is read back by the old ones
	for k in changes:
		data[k] = changes[k]
	new_game(keep_menu and not in_play())


# ── your taps ───────────────────────────────────────────────────────────────
## Every tap on a point either does something or says why not.
func tap_point(p: int) -> void:
	if problems.active() and problems.blocks_tap():
		return
	if R.is_over(st):
		sheets.show_result()
		return
	if busy != "":
		_refuse(tr("The last turn is being shown.") if busy == "again" else tr("Wait: %s is playing.") % opponent())
		return
	var side: int = st["turn"]
	var v: int = st["board"][p]
	if st["taking"]:
		if p in R.can_take(st):
			_do(R.take_code(p))
		elif v == 2 - side:
			_refuse(tr("Safe in a mill. Take a stone with a dashed ring."))
		else:
			_refuse(tr("Mill! Take a stone with a dashed ring."))
		return
	if R.phase(st, side) == "place":
		if v == 0:
			_do(R.place_code(p))
		else:
			_refuse(tr("Taken. Place on a ringed point."))
		return
	if v == side + 1:
		if R.targets(st, p).is_empty():
			sel = -1
			_refuse(tr("That stone is shut in. Pick a haloed one."))
		else:
			sel = -1 if sel == p else p
			warn = ""
			Feedback.play("tap", self)
			render()
	elif v != 0:
		_refuse(tr("That is not your stone."))
	elif sel < 0:
		_refuse(tr("Pick one of your haloed stones first."))
	elif p in R.targets(st, sel):
		_do(R.move_code(sel, p))
	else:
		_refuse(tr("Too far. A stone moves one step along a line."))


func _refuse(why: String) -> void:
	warn = why
	Feedback.play("error", self)
	render()


func _do(code: int) -> void:
	var before: Array = st["board"].duplicate()
	var side: int = st["turn"]
	var flew: bool = R.kind(code) == "move" and not R.to(code) in R.adjacent(R.from(code))
	var next := R.play(st, code)
	if next == st:
		return
	st = next
	_clear_marks()
	if problems.active():
		problems.after_step(before, code, side)
		return
	Words.mark_coach(self, code, flew, not st["mills"].is_empty())
	Feedback.play("chime" if not st["mills"].is_empty() else "place", self)
	board.play_back(before, [code], side, func() -> void: pass, true)
	if R.is_over(st):
		_finish()
		return
	persist()
	render()
	if _computers_turn():
		_start_computer()


func can_undo() -> bool:
	if problems.active():
		return problems.can_undo()
	if busy != "" or R.is_over(st) or st["log"].is_empty():
		return false
	return data["two"] or 0 in st["by"]


## Against the computer: back to just before your last turn, with your take and the reply.
## Two players: back one step.
func undo() -> void:
	if not can_undo():
		return
	if problems.active():
		problems.undo()
		return
	var keep: int = st["log"].size() - 1 if data["two"] else R.last_turn_start(st, 0)
	_new_epoch()
	st = R.replay(st["first"], st["fly"], st["log"].slice(0, keep))
	_clear_marks()
	persist()
	render()
	if _computers_turn():
		_start_computer()


func hint() -> void:
	if problems.active():
		problems.hint()
		return
	if not my_turn():
		return
	var h := AI.hint(st, search)
	if h["steps"].is_empty():
		return
	sel = -1
	warn = ""
	hint_steps = h["steps"]
	hint_why = Words.hint_why(self, h["kind"])
	render()


## Plays the other side's last turn again on the board, step by step.
func show_again() -> void:
	var last := trail()
	if busy != "" or last.is_empty():
		return
	var who: int = last["side"]
	var at := R.last_turn_start(st, who)
	var before := R.replay(st["first"], st["fly"], st["log"].slice(0, at))
	if before.is_empty():
		return
	var mine := epoch
	busy = "again"
	warn = ""
	render()
	board.play_back(before["board"], last["steps"], who, func() -> void:
		if mine == epoch:
			busy = ""
			warn = ""
			render())


# ── the computer ────────────────────────────────────────────────────────────
## Seeded by the game and its steps, so undoing and replaying the same turn gets the same answer.
func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data["game_no"], st["log"]])
	return rng


func _start_computer() -> void:
	busy = "think"
	render()
	var mine := epoch
	var snapshot := st.duplicate(true)
	var level: String = data["level"]
	var rng := _rng()
	if instant or not OS.has_feature("threads"):
		_computer_plays(mine, AI.choose(snapshot, level, rng, search, sharp_nodes))
		return
	# The search runs off the main thread, so the screen never waits for it.
	search.cancel = false
	var started := Time.get_ticks_msec()
	var worker := Thread.new()
	thinker = worker
	worker.start(func() -> void:
		var found := AI.choose(snapshot, level, rng, search, sharp_nodes)
		_thought.call_deferred(mine, found, started, worker))


func _thought(mine: int, found: Dictionary, started: int, worker: Thread) -> void:
	if mine != epoch or worker != thinker:
		return  # the game was replaced; _stop_thinking has already joined this thread
	worker.wait_to_finish()
	thinker = null
	var wait := THINK_MIN - (Time.get_ticks_msec() - started) / 1000.0
	if wait > 0.0 and is_inside_tree():
		get_tree().create_timer(wait).timeout.connect(_computer_plays.bind(mine, found))
	else:
		_computer_plays(mine, found)


func _stop_thinking() -> void:
	if thinker != null:
		search.cancel = true
		thinker.wait_to_finish()
		thinker = null
	search.cancel = false


func _computer_plays(mine: int, found: Dictionary) -> void:
	if mine != epoch or not is_inside_tree():
		return
	if not _computers_turn() or found["steps"].is_empty():
		busy = ""
		render()
		return
	var before: Array = st["board"].duplicate()
	var took := false
	for code in found["steps"]:
		var next := R.play(st, code)
		if next == st:
			push_error("The computer chose an illegal step: %d" % code)
			break
		st = next
		took = took or R.kind(code) == "take"
	_clear_marks()
	took_note = took
	persist()
	busy = "show"
	render()
	Feedback.play("chime" if took else "place", self)
	board.play_back(before, R.last_turn(st, 1), 1, _computer_done.bind(mine))


func _computer_done(mine: int) -> void:
	if mine != epoch:
		return
	busy = ""
	warn = ""
	if R.is_over(st):
		_finish()
	elif _computers_turn():
		_start_computer()  # only after a damaged step; a whole turn always passes the move
	else:
		render()


# ── the end ─────────────────────────────────────────────────────────────────
func _finish() -> void:
	if problems.active():
		return  # a problem is never a finished game
	busy = ""
	sel = -1
	warn = ""
	hint_steps = []
	if not data["counted"]:
		data["counted"] = true
		data["finished"] = int(data["finished"]) + 1
		data["coach"] = Palette.COACH_DONE
		if data["two"]:
			data["two_played"] = int(data["two_played"]) + 1
		else:
			var r: Dictionary = data["records"].get(data["level"], {"played": 0, "won": 0, "drawn": 0}).duplicate()
			r["played"] += 1
			r["won"] += 1 if R.winner(st) == 0 else 0
			r["drawn"] += 1 if R.winner(st) == -1 else 0
			data["records"][data["level"]] = r
		review.record_completion(data["finished"])
	persist()
	render()
	if instant or motion.reduced_motion:
		_show_result.call_deferred(epoch)
	else:  # let the last step be seen before the sheet covers it
		get_tree().create_timer(1.1).timeout.connect(_show_result.bind(epoch))


## A sheet someone is reading is not replaced; the result waits until it closes.
func _show_result(mine: int) -> void:
	if mine != epoch or not is_inside_tree():
		return
	result_waiting = sheet_layer.get_child_count() > 0
	if not result_waiting:
		sheets.show_result()


## The result sheet was closed and nothing is happening: the one pause where the system
## review request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, R.is_over(st) and busy == "")


# ── render ──────────────────────────────────────────────────────────────────
func result_text() -> String:
	return Words.result(self)


func reason_text() -> String:
	return Words.reason(self)


func status_text() -> String:
	return Words.status(self)


func render() -> void:
	if board == null or status == null or not is_inside_tree():
		return
	title_sub.text = problems.subtitle() if problems.active() else tr("Nine Men's Morris")
	status.text = status_text()
	# The line under the name is the first thing to go on a short screen or with Larger text. A
	# problem's number then takes the place of the name.
	title_sub.visible = get_viewport_rect().size.y >= SUBTITLE_MIN_HEIGHT and not Display.large_text
	title_label.text = problems.subtitle() if problems.active() and not title_sub.visible else "Millpond"
	for p in plaques:
		p.refresh()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	again_btn.disabled = busy != "" or trail().is_empty()
	problems.refresh_buttons()
	board.refresh()
	status.accessibility_description = problems.spoken_prefix() + board.description()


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
				nudges.offer(problems.normal_state(), data["two"], Palette.NAMES[data["level"]], ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_no: int) -> void:
	QaStage.reset(self, seed_no)


func qa_play(count: int, level: String = "steady") -> void:
	QaStage.play(self, count, level)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
