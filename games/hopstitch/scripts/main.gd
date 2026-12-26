extends Control
## Hopstitch: flow, state and the play screen. Rules are in rules.gd, the other sides in
## ai.gd, drawing in star.gd and sewn.gd, sheets in sheets.gd, saved data in save.gd.
## See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Star = preload("res://scripts/star.gd")
const Tape = preload("res://scripts/tape.gd")
const Glyph = preload("res://scripts/glyph.gd")
const QaAutoplay = preload("res://scripts/qa_autoplay.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Fit = preload("res://scripts/fit.gd")
const Walk = preload("res://scripts/walk.gd")
const Reasons = preload("res://scripts/reasons.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const PAUSE := 0.32  # seconds before another side moves
const PAUSE_FAST := 0.12
const RELEASE := 2  # raise with every store release (review request limit)

var data: Dictionary = {}  # saved settings and records, see save.gd
var st: Dictionary = {}  # the current game, see rules.gd
var busy := false
var epoch := 0  # raised when a game is replaced, so a waiting move is dropped
var warn := ""
var why_text := ""
var picked := -1  # your button in the air
var reach := {}  # where it can go: hole -> path
var aim := -1  # the hole whose path is drawn, waiting for the second tap
var hinted := false  # picked and aim come from the hint
var result_pending := false  # over, but the result is not shown yet: the action row keeps its place
var result_waiting := false  # the game ended while a sheet was open
var using_keys := false  # a keyboard or controller was used last, so focus should show
var instant := false

var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var walk_ui := Walk.new(self)  # looking back at a finished game
var sheets: Sheets
var star: Star
var tape: Tape
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var court: VBoxContainer  # the star and the tape, with spare height above and below
var title_label: Label
var quit_app: Callable  # replaced by tests, so no test really quits
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var move_btn: Button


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
	result_pending = false
	walk_ui.forget()
	motion.reduced_motion = data["reduced_motion"]
	st = R.replay(data["n"], data["first"], data["log"])
	if data["log"].is_empty():
		_deal()
	_clear_marks()
	rebuild()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		using_keys = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		using_keys = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_sheet()


func _close_sheet() -> bool:
	var open := sheet_layer.get_child_count() > 0
	if open:
		sheets.close_and_return()
	return open


func _resume() -> void:
	if R.is_over(st):
		if data["counted"]:
			sheets.show_result.call_deferred()
		else:
			_finish()
	elif _others_turn():
		_start_others()


## Sets out a full star, or a short game with everyone's first moves made.
func _deal() -> void:
	st = AI.opening(data["n"], data["first"], data["game_no"]) if data["short"] else R.new_game(data["n"], data["first"])
	data["lead"] = st["log"].size()


## Moves you have made yourself in this game.
func my_moves() -> int:
	return st["by"].slice(data["lead"]).count(0)


## The whole finished game is saved while looking back, never the position being looked at.
func persist() -> void:
	data["log"] = full_state()["log"].duplicate(true)
	data["n"] = st["n"]
	data["first"] = st["first"]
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
	_clear_marks()
	pal = Palette.tokens(data["look"])
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_fit_page()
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


## Atkinson Hyperlegible for text wherever it has every letter (Latin scripts); Nunito, which
## also has Cyrillic and Vietnamese, for the rest; Lato for Greek. One word never mixes two designs.
func _fonts() -> void:
	f_title = Look.font("res://fonts/Nunito-Variable.ttf", 900)
	f_num = Look.font("res://fonts/Nunito-Variable.ttf", 900, {}, {"lnum": 1})
	if TranslationServer.get_locale() == "el":  # the others have only a few Greek letters
		f_title = Look.font("res://fonts/Lato-Greek-Bold.ttf", 700)
		f_ui = Look.font("res://fonts/Lato-Greek-Regular.ttf", 400)
		f_ui_bold = f_title
		I18n.attach_fallbacks([f_title, f_ui, f_num])
		return
	var plain: Font = load("res://fonts/AtkinsonHyperlegible-Regular.ttf")
	var sample := I18n.translated_sample()
	var covers := range(sample.length()).all(func(i: int) -> bool: return sample.unicode_at(i) <= 0x20 or plain.has_char(sample.unicode_at(i)))
	if covers:
		f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
		f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	else:
		f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
		f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_title, f_num, f_ui, f_ui_bold]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


## A pill, like a wooden toggle. `strong` is the main key.
func pill(text: String, spoken: String, w: float, strong: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(14, 6, 14, 6)
	var fill: Color = pal["key"] if strong else pal["ground"]
	var ink: Color = pal["on_key"] if strong else pal["ink"]
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(fill, 26, pal["key"], 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(fill if strong else pal["panel"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(pal["key"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(pal["ground"], 26, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(pal["ink"], 26), "ink": ink, "ink_disabled": pal["soft"]}, f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", pal["on_key"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_key"])
	b.add_theme_color_override("icon_normal_color", ink)
	b.add_theme_color_override("icon_hover_color", ink)
	b.add_theme_color_override("icon_focus_color", ink)
	b.add_theme_color_override("icon_pressed_color", pal["on_key"])
	b.add_theme_color_override("icon_hover_pressed_color", pal["on_key"])
	b.add_theme_color_override("icon_disabled_color", Color(pal["soft"], 0.6))
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = pal["ground"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(pal["soft"], 0.09, 96))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 2 if side in ["left", "right"] else 8)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_court()
	status = Look.label(page, "", f_ui_bold, 18, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 46
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_live = AccessibilityServer.LIVE_POLITE
	_build_actions()
	scroll.resized.connect(_fit_page)
	# The actions row and the header take their widths only in layout; fit again once they have.
	page.resized.connect(func() -> void: _fit_page.call_deferred())
	fx_layer = _layer(90)
	sheet_layer = _layer(100)


## The star and the tape under it. Spare height is shared by the two spacers, above and below.
func _build_court() -> void:
	court = VBoxContainer.new()
	court.add_theme_constant_override("separation", 0)
	court.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	court.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(court)
	court.add_child(_spacer())
	star = Star.new()
	star.setup(self)
	star.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	star.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	star.tapped.connect(tap_hole)
	court.add_child(star)
	star.rebuild_tags()
	tape = Tape.new()
	tape.host = self
	tape.custom_minimum_size = Vector2(0, 44)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	court.add_child(tape)
	court.add_child(_spacer())


## A flexible gap, see _build_court().
func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Menu, the woven label, Help.
func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	menu_btn = pill("", tr("Menu"), 52)
	menu_btn.icon = Glyph.texture("menu")
	menu_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(menu_btn, func() -> void: sheets.open_menu())
	row.add_child(menu_btn)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titles.add_theme_constant_override("separation", -5)
	row.add_child(titles)
	title_label = Look.label(titles, "Hopstitch", f_title, 25, pal["key"], HORIZONTAL_ALIGNMENT_CENTER)
	title_sub = Look.label(titles, "", f_ui, 16, pal["soft"], HORIZONTAL_ALIGNMENT_CENTER)
	help_btn = pill("?", tr("Help"), 52)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed"]:  # stays round with Larger text
		var face := help_btn.get_theme_stylebox(state) as StyleBoxFlat
		face.content_margin_top = 0.0
		face.content_margin_bottom = 0.0
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(help_btn, func() -> void: sheets.open_help())
	row.add_child(help_btn)


func _build_actions() -> void:
	# A flow, so long words with Larger text move to a second row instead of breaking.
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	page.add_child(row)
	undo_btn = pill(tr("Undo"), tr("Undo"), 60)
	undo_btn.icon = Glyph.texture("undo")
	_on(undo_btn, undo)
	hint_btn = pill(tr("Hint"), tr("Hint"), 60)
	hint_btn.icon = Glyph.texture("hint")
	_on(hint_btn, hint)
	move_btn = pill(tr("Move"), tr("Move"), 60, true)
	_on(move_btn, commit)
	for b in [undo_btn, hint_btn, move_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover", "pressed", "disabled"]:  # three long words still share a row
			var face := b.get_theme_stylebox(state) as StyleBoxFlat
			face.content_margin_left = 9.0
			face.content_margin_right = 9.0
		row.add_child(b)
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
func side_name(side: int) -> String:
	return tr("You") if side == 0 else Palette.NAMES[R.start_of(st, side)]


## The side to talk about: the winner, or whoever is furthest on besides you.
func rival() -> String:
	var game := full_state()
	if R.is_over(game):
		return side_name(game["winner"])
	var best := 1
	for side in range(1, game["n"]):
		if Tape.progress(game, side) > Tape.progress(game, best):
			best = side
	return side_name(best)


## Over, or looking back at a finished game.
func is_done() -> bool:
	return walk_ui.active() or R.is_over(st)


## The game itself, also while an earlier position of it is on the star.
func full_state() -> Dictionary:
	return walk_ui.full if walk_ui.active() else st


func _others_turn() -> bool:
	return st["turn"] != 0 and not is_done()


func my_turn() -> bool:
	return not busy and not is_done() and st["turn"] == 0


## The moves made since your last one. Their paths stay drawn until you move.
func trail() -> Array:
	var out: Array = []
	if walk_ui.active():
		return out
	var i: int = st["by"].size() - 1
	while i >= int(data["lead"]) and st["by"][i] != 0:
		out.push_front(i)
		i -= 1
	return out


static func hops_of(path: Array) -> int:
	return path.size() - 1 if R.distance(path[0], path[1]) == 2 else 0


## The holes a tap can mean now: your buttons that can move, and the lit holes.
func live_holes() -> Array:
	if not my_turn():
		return []
	return R.holes_of(st, 0) + reach.keys()


func _clear_marks() -> void:
	warn = ""
	why_text = ""
	_drop()


func _drop() -> void:
	if hinted:
		why_text = ""
	picked = -1
	reach = {}
	aim = -1
	hinted = false


## A new game with the current settings. The side that starts moves on by one.
func new_game() -> void:
	if sheet_layer.get_child_count() > 0:
		sheets.close_sheets()
		menu_btn.grab_focus(not using_keys)
	epoch += 1
	busy = false
	result_waiting = false
	var had_moves: bool = full_state()["log"].size() > int(data["lead"])
	data["game_no"] = int(data["game_no"]) + 1
	data["first"] = (int(data["first"]) + (1 if had_moves else 0)) % int(data["n"])
	data["counted"] = false
	data["practice"] = false
	result_pending = false
	walk_ui.forget()
	_deal()
	_clear_marks()
	star.land()
	star.rebuild_tags()
	Feedback.play("page", self)
	persist()
	render()
	if _others_turn():
		_start_others()


## Changes who you play and starts again.
func set_up(changes: Dictionary) -> void:
	if changes.keys().all(func(k: String) -> bool: return data[k] == changes[k]):
		sheets.close_and_return()  # already chosen: keep the game
		return
	for k in changes:
		data[k] = changes[k]
	if changes.has("n"):
		walk_ui.forget()
		data["first"] = 0
		data["lead"] = 0
		st = R.new_game(data["n"], 0)
	new_game()


## One tap on the star. Your button: pick it up. A lit hole: draw the path. The same hole
## again: move. Anywhere else: put the button down.
func tap_hole(h: int) -> void:
	if not my_turn():
		return
	warn = ""
	if h == -1 or h == picked:
		_drop()
	elif reach.has(h):
		if hinted and h != aim:
			why_text = ""
		if h == aim or not data["twice"]:
			aim = h
			commit()
			return
		aim = h
		hinted = false
		Feedback.play("tap", self)
		_coach(1)
	elif st["board"][h] == 0:
		_drop()
		var m := R.moves_from(st, h)
		if m.is_empty():
			warn = tr("That one cannot move now.")
			Feedback.play("error", self)
		else:
			picked = h
			reach = m
			Feedback.play("tap", self)
			_coach(0)
	render()


## Makes the move whose path is drawn.
func commit() -> void:
	if not my_turn() or aim < 0 or not reach.has(aim):
		return
	var from := picked
	var to := aim
	data["coach"] = maxi(data["coach"], 4 if my_moves() > 0 else 3)
	_clear_marks()
	_move(from, to)
	if R.is_over(st):
		_finish()
		return
	persist()
	render()
	if _others_turn():
		_start_others()


## Plays a move and starts its flight. Returns the seconds the flight takes.
func _move(from: int, to: int) -> float:
	var side: int = st["turn"]
	st = R.play(st, from, to)
	Feedback.play("chime" if R.point_of(to) == R.goal_of(st, side) and side == 0 else "place", self)
	return star.fly(R.start_of(st, side), st["paths"][-1])


func _coach(step: int) -> void:
	if int(data["coach"]) == step:
		data["coach"] = step + 1


func can_undo() -> bool:
	return not busy and not is_done() and my_moves() > 0


## Back to just before your last move, with everything the others did after it.
func undo() -> void:
	if not can_undo():
		return
	var keep: int = st["by"].rfind(0)
	epoch += 1
	st = R.replay(st["n"], st["first"], st["log"].slice(0, keep))
	_clear_marks()
	star.land()
	persist()
	render()


## Shows a good move as if you had tapped it; pressed again, it makes that move.
func hint() -> void:
	if not my_turn():
		return
	if hinted:
		commit()
		return
	var m := AI.hint(st)
	if m.is_empty():
		return
	warn = ""
	picked = m["from"]
	reach = R.moves_from(st, picked)
	aim = m["to"]
	hinted = true
	why_text = Reasons.of(m)
	render()


# ── the other sides ─────────────────────────────────────────────────────────
func _start_others() -> void:
	busy = true
	render()
	if instant:
		while _others_turn():
			_other_step(epoch)
		return
	_wait_for_step(0.0 if star.flying.is_empty() else star.HOP * (star.flying["path"].size() - 1))


func _wait_for_step(after: float) -> void:
	var mine := epoch
	var rest := PAUSE_FAST if data["fast"] else PAUSE
	get_tree().create_timer(after + rest).timeout.connect(func() -> void:
		if is_inside_tree() and mine == epoch:
			_other_step(mine))


func _other_step(mine: int) -> void:
	if mine != epoch or not _others_turn():
		busy = false
		render()
		return
	# Seeded by game and move, so undoing and repeating a move gets the same answer.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data["game_no"], st["log"]])
	var m := AI.choose(st, data["level"], rng)
	if m.is_empty():  # rules.gd never gives the turn to a side without a move
		busy = false
		return
	var flight := _move(m["from"], m["to"])
	busy = _others_turn()
	if R.is_over(st):
		_finish()
		return
	persist()
	render()
	if busy and not instant:
		_wait_for_step(flight)


# ── the end ─────────────────────────────────────────────────────────────────
func _finish() -> void:
	busy = false
	_clear_marks()
	if not data["counted"]:
		data["counted"] = true
		data["finished"] = int(data["finished"]) + 1
		data["coach"] = Palette.COACH.size()
		if not data["practice"]:  # practice games change no record
			var r: Dictionary = data["records"].get(data["level"], {"played": 0, "won": 0}).duplicate()
			r["played"] += 1
			r["won"] += 1 if st["winner"] == 0 else 0
			data["records"][data["level"]] = r
		review.record_completion(data["finished"])
	result_pending = true
	persist()
	render()
	if instant or motion.reduced_motion:
		_show_result.call_deferred(epoch)
	else:  # let the last button land before the sheet covers them
		get_tree().create_timer(1.0).timeout.connect(_show_result.bind(epoch))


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
	return tr("You win.") if st["winner"] == 0 else tr("%s wins.") % side_name(st["winner"])


func status_text() -> String:
	if walk_ui.active():
		return walk_ui.status()
	if R.is_over(st):
		return result_text()
	if busy:
		return tr("%s is moving.") % side_name(st["turn"])
	if warn != "":
		return warn
	if hinted:
		return tr("Follow the thread. Tap ? for why.")
	var step := int(data["coach"])
	if step < 3:
		return tr(Palette.COACH[step])
	if aim >= 0:
		var hops := hops_of(reach[aim])
		if R.is_trade(st, aim):
			return tr("Trades places. Tap again to move.")
		return tr("Hops: %d. Tap again to move.") % hops if hops > 0 else tr("One step. Tap again to move.")
	if picked >= 0:
		return tr("Tap a lit hole to see the path.")
	if step == 3:
		return tr(Palette.COACH[3])
	return tr("Your turn.")


func render() -> void:
	if star == null or status == null or not is_inside_tree():
		return
	title_sub.text = "%s · %s" % [tr("Sides: %d") % st["n"], tr(Palette.LEVEL_NAMES[data["level"]])]
	if data["practice"]:
		title_sub.text += " · " + tr("Practice")
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	move_btn.disabled = aim < 0 or not my_turn()
	walk_ui.refresh()
	star.refresh()
	tape.queue_redraw()
	status.accessibility_description = star.description()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top, then ends looking back, then saves and leaves.
			if is_node_ready() and not sheets.back() and not walk_ui.back_to_end():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and Nudges.available():
				nudges.offer(full_state(), rival(), ReviewBridge.local_day_ordinal() + 2, data["lead"])


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh six-sided game against the steady level, for the store's second picture.
func qa_reset(seed_no: int, sides: int = 6, level: String = "steady") -> void:
	QaStage.reset(self, seed_no, sides, level)


func qa_play_moves(count: int) -> void:
	QaStage.play_moves(self, count)


func _qa_moves(count: int) -> void:
	QaStage.moves(self, count)


func _qa_aim(least: int = 0) -> bool:
	return QaStage.aim(self, least)


## A mode may carry looks in front: "day-mid", "dusk-large-help", "high-six".
func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
