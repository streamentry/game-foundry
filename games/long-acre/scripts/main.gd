extends Control
## Long Acre: flow, state and the play screen. Rules are in rules.gd, the computer in ai.gd,
## drawing in field.gd, sheets in sheets.gd, saved data in save.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Field = preload("res://scripts/field.gd")
const Plaque = preload("res://scripts/plaque.gd")
const Balance = preload("res://scripts/balance.gd")
const Tick = preload("res://scripts/tick.gd")
const QaAutoplay = preload("res://scripts/qa_autoplay.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const LookBack = preload("res://scripts/look_back.gd")
const Walk = preload("res://scripts/walk.gd")
const Fit = preload("res://scripts/fit.gd")
const QaStage = preload("res://scripts/qa_stage.gd")

const STEP := 0.42  # seconds between the computer's hedges
const RELEASE := 2  # raise with every store release (review request limit)

var data: Dictionary = {}  # saved settings and records, see save.gd
var st: Dictionary = {}  # the current game, see rules.gd
var busy := false
var epoch := 0  # raised when a game is replaced, so a waiting computer move is dropped
var note := ""
var warn := ""
var gift_why := ""
var hint_why := ""
var result_pending := false  # over, but the result is not shown yet: the action row keeps its place
var result_waiting := false  # the game ended while a sheet was open
var using_keys := false  # a keyboard or controller was used last, so focus should show
var why_text: String:
	get:
		return "\n\n".join([gift_why, hint_why].filter(func(t: String) -> bool: return t != ""))
var gift: Array = []  # fields the computer left on purpose
var hint_edge := -1
var show_lanes := false
var instant := false
var walk: Array = []  # the full log of the finished game while looking back
var walk_at := -1  # the position being looked at, -1 when not looking back
var costly_cache := {}
var costly_known := false

var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var sheets: Sheets
var field: Field
var plaques: Array = []
var balance: Balance
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var lanes_btn: Button
var walk_ui: Walk
var title_label: Label
var quit_app: Callable  # replaced by tests, so no test really quits


func _ready() -> void:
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


## Takes over saved data (at launch, or from a restored backup) and shows its game.
func _adopt(d: Dictionary) -> void:
	data = d
	epoch += 1
	busy = false
	result_waiting = false
	_forget_walk()
	motion.reduced_motion = data["reduced_motion"]
	show_lanes = data["lanes"]
	st = R.replay(data["n"], data["first"], data["log"])
	_clear_marks()
	_find_gift()
	rebuild()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		using_keys = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		using_keys = false


func _resume() -> void:
	if R.is_over(st):
		if data["counted"]:
			sheets.show_result.call_deferred()
		else:
			_finish()
	elif _computers_turn():
		_start_computer()


## The whole finished game is saved while looking back, never the position being looked at.
func persist() -> void:
	data["log"] = full_log().duplicate()
	data["n"] = st["n"]
	data["first"] = st["first"]
	data["lanes"] = show_lanes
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
	hint_edge = -1
	hint_why = ""
	warn = ""
	pal = Palette.tokens(data["look"])
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_fit_page()
	_find_gift()
	render()


func _drop_children() -> void:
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
	f_title = Look.font("res://fonts/Arvo-Bold.ttf", 700)
	f_num = Look.font("res://fonts/Arvo-Bold.ttf", 700, {}, {"lnum": 1})
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 700)
	if not I18n.sets_whole_words(f_title, f_ui_bold):
		f_title = Look.font("res://fonts/Manrope-Variable.ttf", 800)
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
	Look.dress(b, {"normal": Look.box(pal["panel"], 12, pal["soft"], 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(pal["soil"], 12, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(pal["hedge"], 12, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(pal["ground"], 12, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(pal["ink"], 12), "ink": pal["ink"], "ink_disabled": Color(pal["soft"], 0.75)}, f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", pal["on_hedge"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_hedge"])
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = pal["ground"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side != "bottom" else 12)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_score()
	field = Field.new()
	field.setup(self)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.planted.connect(tap_edge)
	page.add_child(field)
	field.rebuild(st["n"])
	status = Look.label(page, "", f_ui_bold, 18, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 50
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_live = AccessibilityServer.LIVE_POLITE
	_build_actions()
	scroll.resized.connect(_fit_page)
	fx_layer = _layer(90)
	sheet_layer = _layer(100)


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	title_label = Look.label(titles, "Long Acre", f_num, 26, pal["ink"])
	title_sub = Look.label(titles, "", f_ui, 16, pal["soft"])
	help_btn = ghost("?", tr("Help"), 52)
	help_btn.add_theme_font_override("font", f_num)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(help_btn, func() -> void: sheets.open_help())
	row.add_child(help_btn)
	menu_btn = ghost(tr("Menu"), tr("Menu"), 76)
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(menu_btn, func() -> void: sheets.open_menu())
	row.add_child(menu_btn)


func _build_score() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	plaques.clear()
	for side in 2:
		var p := Plaque.new()
		p.setup(self, side)
		row.add_child(p)
		plaques.append(p)
	balance = Balance.new()
	balance.host = self
	balance.custom_minimum_size = Vector2(0, 16)
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(balance)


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
	lanes_btn = ghost(tr("Lanes"), tr("Lanes"), 60)
	lanes_btn.accessibility_description = tr("Shows how many fields each lane gives away.")
	_on(lanes_btn, toggle_lanes)
	for b in [undo_btn, hint_btn, lanes_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	walk_ui = Walk.new(self)
	walk_ui.build(row)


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


# ── flow ────────────────────────────────────────────────────────────────────
func opponent() -> String:
	return Palette.NAMES[data["level"]]


func side_name(side: int) -> String:
	if data["two"]:
		return tr("Wheat") if side == 0 else tr("Flax")
	return tr("You") if side == 0 else opponent()


## Over, or looking back at a finished game.
func is_done() -> bool:
	return walk_at >= 0 or R.is_over(st)


## The whole game: the saved move list, also while looking back.
func full_log() -> Array:
	return walk if walk_at >= 0 else st["log"]


func full_state() -> Dictionary:
	return R.replay(st["n"], st["first"], walk) if walk_at >= 0 else st


## The position looked at: the hedges planted so far, or all of them.
func position() -> int:
	return walk_at if walk_at >= 0 else full_log().size()


func costly_hedge() -> Dictionary:
	if not costly_known:
		costly_cache = LookBack.costly(full_state(), data["two"])
		costly_known = true
	return costly_cache


func _forget_walk() -> void:
	result_pending = false
	walk = []
	walk_at = -1
	costly_known = false


func _computers_turn() -> bool:
	return not data["two"] and st["turn"] == 1 and not is_done()


func my_turn() -> bool:
	return not busy and not is_done() and not _computers_turn()


## Hedges the other side has planted since your last turn. They stay marked for the whole of
## your turn, also after you close a field.
func trail() -> Array:
	var out: Array = []
	if walk_at >= 0:
		return [st["log"][-1]] if not st["log"].is_empty() else out
	var by: Array = st["by"]
	var i := by.size() - 1
	if not busy and not R.is_over(st):
		while i >= 0 and by[i] == st["turn"]:
			i -= 1
	if i < 0 or (by[i] == 0 and not data["two"]):
		return out
	var who: int = by[i]
	while i >= 0 and by[i] == who:
		out.push_front(st["log"][i])
		i -= 1
	return out


func _clear_marks() -> void:
	note = ""
	warn = ""
	hint_edge = -1
	hint_why = ""
	gift = []
	gift_why = ""


## A new game with the current settings. The side that starts alternates.
func new_game() -> void:
	if sheet_layer.get_child_count() > 0:
		sheets.close_sheets()
		menu_btn.grab_focus(not using_keys)
	epoch += 1
	busy = false
	result_waiting = false
	var had_moves := not full_log().is_empty()
	data["game_no"] = int(data["game_no"]) + 1
	data["first"] = 1 - int(data["first"]) if had_moves else int(data["first"])
	data["counted"] = false
	data["practice"] = false
	_forget_walk()
	st = R.new_game(data["n"], data["first"])
	_clear_marks()
	field.rebuild(st["n"])
	Feedback.play("page", self)
	persist()
	render()
	if _computers_turn():
		_start_computer()


## Changes who you play, or the board, and starts again.
func set_up(changes: Dictionary) -> void:
	if changes.keys().all(func(k: String) -> bool: return data[k] == changes[k]):
		sheets.close_and_return()  # already chosen: keep the game
		return
	for k in changes:
		data[k] = changes[k]
	new_game()


func tap_edge(e: int) -> void:
	if not my_turn() or not R.can_play(st, e):
		return
	var won := R.closes(st["n"], st["drawn"], e)
	_clear_marks()
	_plant(e, won)
	_coach(won)
	if R.is_over(st):
		_finish()
		return
	persist()
	render()
	if _computers_turn():
		_start_computer()


func _plant(e: int, won: Array) -> void:
	st = R.play(st, e)
	Feedback.play("place" if won.is_empty() else "chime", self)
	field.animate(e, won)


func _coach(won: Array) -> void:
	match int(data["coach"]):
		0:
			data["coach"] = 1
		1:
			if not won.is_empty():
				data["coach"] = 2
		2:
			data["coach"] = 3


func can_undo() -> bool:
	return not busy and not is_done() and st["by"].size() > 0 and (data["two"] or 0 in st["by"])


## Back to just before your last hedge, with everything the computer planted after it.
func undo() -> void:
	if not can_undo():
		return
	var keep: int = st["by"].size() - 1
	while not data["two"] and st["by"][keep] != 0:
		keep -= 1
	epoch += 1
	st = R.replay(st["n"], st["first"], st["log"].slice(0, keep))
	_clear_marks()
	_find_gift()
	persist()
	render()


func hint() -> void:
	if not my_turn():
		return
	var h := AI.hint(st["n"], st["drawn"])
	hint_edge = h["edge"]
	warn = ""
	match h["kind"]:
		"take":
			hint_why = tr("It closes a field, and you plant again.")
		"safe":
			hint_why = tr("It leaves no field one hedge from closing.")
		"leave":
			hint_why = (tr("Leave these fields on purpose: %d. Close them and you must open a lane yourself.") if h["forced"]
				else tr("Leave these fields on purpose: %d. Here that is worth more than closing them.")) % h["count"]
		_:
			hint_why = (tr("Every hedge gives something away now. This is the best deal left. Fields it gives: %d.") if h["forced"]
				else tr("It gives fields away on purpose, because that wins more later. Fields it gives: %d.")) % h["count"]
	render()


func toggle_lanes() -> void:
	show_lanes = not show_lanes
	warn = tr("No lanes yet.") if show_lanes and R.lanes(st["n"], st["drawn"]).is_empty() else ""
	persist()
	render()


# ── the computer ────────────────────────────────────────────────────────────
func _start_computer() -> void:
	busy = true
	render()
	if instant:
		while _computers_turn():
			_computer_step(epoch)
		return
	_wait_for_step()


func _wait_for_step() -> void:
	var mine := epoch
	get_tree().create_timer(STEP).timeout.connect(func() -> void:
		if is_inside_tree() and mine == epoch:
			_computer_step(mine))


func _computer_step(mine: int) -> void:
	if mine != epoch or not _computers_turn():
		busy = false
		render()
		return
	# Seeded by game and move, so undoing and replaying the same hedge gets the same answer.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data["game_no"], st["log"]])
	var p := AI.choose(st["n"], st["drawn"], data["level"], rng)
	_plant(p["edge"], R.closes(st["n"], st["drawn"], p["edge"]))
	_find_gift()
	busy = _computers_turn()
	if R.is_over(st):
		_finish()
		return
	persist()
	render()
	if busy and not instant:
		_wait_for_step()


## Marks and explains fields the sharp level left on purpose. Read from the move list, so it
## survives a restart, an undo and a change of language. The other levels never do it on purpose.
func _find_gift() -> void:
	gift = []
	gift_why = ""
	note = ""
	if walk_at >= 0 or data["two"] or data["level"] != "sharp" or st["turn"] != 0 or R.is_over(st) or st["by"].is_empty() or st["by"][-1] != 1:
		return
	var p := AI.gift_of(st)
	if p.is_empty():
		return
	gift = AI.left_open(st["n"], st["drawn"])
	note = tr("%s left you %d on purpose. Tap ? for why.") % [opponent(), p["count"]]
	if not p["forced"]:
		gift_why = tr("%s left these fields on purpose. Here that is worth more than closing them.") % opponent()
		return
	gift_why = tr("%s chose not to close these fields. Closing them means planting again, and that would open a lane for you. Now you have to open one.") % opponent()
	gift_why += " " + tr("Fields in the shortest lane left: %d.") % p["lane"]


# ── the end ─────────────────────────────────────────────────────────────────
func _finish() -> void:
	busy = false
	_clear_marks()
	costly_known = false
	if not data["counted"]:
		data["counted"] = true
		data["finished"] = int(data["finished"]) + 1
		data["coach"] = Palette.COACH.size()
		if not data["two"] and not data["practice"]:  # practice games change no record
			var r: Dictionary = data["records"].get(data["level"], {"played": 0, "won": 0, "tied": 0}).duplicate()
			r["played"] += 1
			r["won"] += 1 if R.winner(st) == 0 else 0
			r["tied"] += 1 if R.winner(st) == -1 else 0
			data["records"][data["level"]] = r
		review.record_completion(data["finished"])
	result_pending = true
	persist()
	render()
	if instant or motion.reduced_motion:
		_show_result.call_deferred(epoch)
	else:  # let the last fields be sown before the sheet covers them
		get_tree().create_timer(0.9).timeout.connect(_show_result.bind(epoch))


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
	review.maybe_request_review(RELEASE, R.is_over(st) and not busy)


## Focus a sheet's control once the sheet has its size. A sheet to read (`top`) stays at its
## first line. Lives here because a sheet can be replaced while this waits.
func focus_later(b: Control, top: bool) -> void:
	for _i in 2:
		await get_tree().process_frame
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	b.grab_focus(not using_keys)
	await get_tree().process_frame
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var sc: Node = b.get_parent()
	while sc != null and not sc is ScrollContainer:
		sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).scroll_vertical = 0
		if not top:
			(sc as ScrollContainer).ensure_control_visible(b)


# ── render ──────────────────────────────────────────────────────────────────
func result_text() -> String:
	var w := R.winner(st)
	if w == -1:
		return tr("A tie.")
	if w == 0 and not data["two"]:
		return tr("You win.")
	return tr("%s wins.") % side_name(w)


func status_text() -> String:
	if walk_at >= 0:
		return walk_ui.status()
	if R.is_over(st):
		return result_text()
	if busy:
		return tr("%s is planting.") % opponent()
	if warn != "":
		return warn
	if hint_edge >= 0:
		return tr("Try the dashed hedge. Tap ? for why.")
	if note != "":
		return note
	if int(data["coach"]) < Palette.COACH.size():
		return tr(Palette.COACH[data["coach"]])
	if data["two"]:
		return tr("%s to plant.") % side_name(st["turn"])
	return tr("Your turn.")


func render() -> void:
	if field == null or status == null or not is_inside_tree():
		return
	title_sub.text = "%d × %d · %s" % [st["n"], st["n"], tr("Two players") if data["two"] else opponent()]
	if data["practice"] and not data["two"]:
		title_sub.text += " · " + tr("Practice")
	status.text = status_text()
	for p in plaques:
		p.refresh()
	balance.queue_redraw()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	lanes_btn.icon = Tick.texture(pal["ink"]) if show_lanes else null
	lanes_btn.accessibility_name = tr("%s, selected") % tr("Lanes") if show_lanes else tr("Lanes")
	walk_ui.refresh()
	field.refresh()
	status.accessibility_description = field.description()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top; with none open it saves and leaves.
			# While looking back it returns to the end of the game first.
			if is_node_ready() and not sheets.back() and not walk_ui.back_to_end():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and Nudges.available():
				nudges.offer(full_state(), data["two"], opponent(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
func qa_reset(seed_no: int) -> void:
	QaStage.reset(self, seed_no)


func qa_play_moves(count: int) -> void:
	QaStage.play_moves(self, count)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
