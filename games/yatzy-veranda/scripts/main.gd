extends Control
## Yatzy Veranda: game flow, saving, Maren's turns and QA hooks. Rules: rules.gd.
## Maren: ai.gd. Dice tray: tray.gd. Score card: card.gd. Sheets: sheets.gd.
## Tokens and copy: palette.gd. Identity: linen card, terracotta, sage, walnut tray.
## See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const Tray = preload("res://scripts/tray.gd")
const CardView = preload("res://scripts/card.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Save = preload("res://scripts/save.gd")
const QA = preload("res://scripts/qa.gd")

const SAVE := "user://playtest_v1.json"
const MAREN_START_S := 0.7
const MAREN_STEP_S := 0.9
const COACH_DONE := 3
const SIGNATURE_S := 2.8

# ── state (saved) ───────────────────────────────────────────────────────────
var style: int = R.CLASSIC
var mode: int = P.MODE_SOLO
var names: Array = ["You", P.MAREN_NAME]
var cards: Array = [{}, {}]
var turn := 0
var round_no := 0
var dice: Array = []
var last_dice: Array = []
var held := 0
var rolls := 0
var undo: Dictionary = {}
var best: Array = [0, 0]
var games := 0
var wins := 0
var losses := 0
var coach := 0
var reduced_motion := false

# ── not saved ───────────────────────────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var motion := Motion.new()
var pending_mode: int = P.MODE_SOLO
var pending_style: int = R.CLASSIC
var confirm_new := false
var win_shown := false
var maren_on := false
var maren_reroll := false
var maren_token := 0
var note := ""
var signature_due := false
var tray: Tray
var card_view: CardView
var sheets: Sheets
var page: VBoxContainer
var scroll: ScrollContainer
var f_display: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var subtitle: Label
var title_label: Label
var help_button: Button
var menu_button: Button
var title_room := 0.0
var plate_box: Array = []
var plate_name: Array = []
var plate_total: Array = []
var plate_state: Array = []
var roll_key: Button
var undo_key: Button
var readout: Label
var coach_card: PanelContainer
var coach_label: Label
var fx_layer: Control
var sheet_layer: Control

## The tray's dice, exposed for tests and the motion stagger.
var slots: Array:
	get:
		return tray.dice


func _ready() -> void:
	motion.owner = self
	rng.randomize()
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	pending_mode = mode
	pending_style = style
	render()
	Display.watch(self)
	if maren_turn():
		_maren_arm()
	elif not reduced_motion:
		motion.stagger_in(tray.visible_slots())


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 650, {"opsz": 72}, {"lnum": 1})
	f_num = Look.font(P.FONT_DISPLAY, 700, {"opsz": 48}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 700)


# ── persistence ─────────────────────────────────────────────────────────────
func read_data() -> Dictionary:
	return Save.read(SAVE)


func persist() -> void:
	Save.write(SAVE, {"style": style, "mode": mode, "names": names, "cards": cards, "turn": turn,
		"round": round_no, "dice": dice, "last_dice": last_dice, "held": held, "rolls": rolls,
		"undo": undo, "best": best, "games": games, "wins": wins, "losses": losses,
		"coach": coach, "reduced_motion": reduced_motion})


func _load() -> void:
	var s := read_data()
	if s.is_empty():
		return
	var p := Save.parse_state(s)
	if p.is_empty():
		return   # corrupt or old save: start a fresh game
	style = p["style"]
	mode = p["mode"]
	names = p["names"]
	cards = p["cards"]
	turn = p["turn"]
	round_no = p["round"]
	dice = p["dice"]
	last_dice = p["last_dice"]
	held = p["held"]
	rolls = p["rolls"]
	undo = p["undo"]
	best = p["best"]
	games = p["games"]
	wins = p["wins"]
	losses = p["losses"]
	coach = p["coach"]
	reduced_motion = p["reduced_motion"]


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.LINEN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(P.GRAIN, 0.06, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin_box := MarginContainer.new()
	margin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.add_theme_constant_override("margin_left", 16)
	margin_box.add_theme_constant_override("margin_right", 16)
	margin_box.add_theme_constant_override("margin_top", 8)
	margin_box.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(margin_box)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.add_child(page)
	SafeArea.attach(scroll)
	fx_layer = _layer()
	sheet_layer = _layer()
	_build_header()
	_build_plates()
	tray = Tray.new(self)
	tray.build(page)
	_build_keys()
	_build_coach()
	card_view = CardView.new(self)
	card_view.build(page, style)
	sheets = Sheets.new(self)
	sheets.sheet_layer = sheet_layer


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	page.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	title_label = Look.label(titles, "Yatzy Veranda", f_display, 30, P.TERRACOTTA, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_label.accessibility_name = "Yatzy Veranda"
	title_label.clip_text = true
	subtitle = Look.label(titles, "", f_ui, 16, P.INK)
	help_button = Sheets.make_button("?", open_help, "plain", false, 24)
	help_button.name = "HelpButton"
	help_button.accessibility_name = "Help"
	help_button.custom_minimum_size = Vector2(52, 52)
	help_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	head.add_child(help_button)
	menu_button = Sheets.make_button("Menu", _open_menu, "plain", false, 18)
	menu_button.custom_minimum_size = Vector2(96, 52)
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	head.add_child(menu_button)


func _build_plates() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	for i in range(2):
		var plate := PanelContainer.new()
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(plate)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		plate.add_child(v)
		plate_name.append(Look.label(v, "", f_ui_bold, 17, P.INK))
		plate_total.append(Look.label(v, "0", f_num, 26, P.INK, HORIZONTAL_ALIGNMENT_LEFT, false))
		plate_state.append(Look.label(v, "", f_ui, 16, P.PENCIL))
		plate_box.append(plate)


func _build_keys() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	roll_key = Sheets.make_button("Roll", _on_roll_key, "primary", false, 22)
	roll_key.custom_minimum_size = Vector2(0, 58)
	row.add_child(roll_key)
	undo_key = Sheets.make_button("Undo", _on_undo, "plain", false, 18)
	undo_key.custom_minimum_size = Vector2(104, 58)
	undo_key.size_flags_horizontal = Control.SIZE_SHRINK_END
	undo_key.accessibility_name = "Undo last score"
	row.add_child(undo_key)
	readout = Look.label(page, "", f_ui, 17, P.INK)
	readout.custom_minimum_size = Vector2(0, 24)


func _build_coach() -> void:
	coach_card = PanelContainer.new()
	coach_card.add_theme_stylebox_override("panel", Look.box(P.CARD_ALT, 14, P.TERRACOTTA, 2,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)))
	page.add_child(coach_card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	coach_card.add_child(h)
	coach_label = Look.label(h, "", f_ui_bold, 17, P.INK)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ok := Sheets.make_button("Got it", _got_it, "plain", false, 17)
	ok.custom_minimum_size = Vector2(104, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(ok)


# ── game state helpers ──────────────────────────────────────────────────────
func nplayers() -> int:
	return 1 if mode == P.MODE_SOLO else 2


## The card on screen: the active player's in pass and play, otherwise yours.
func view_player() -> int:
	return turn if mode == P.MODE_PASS else 0


func total_of(i: int) -> int:
	return R.total(style, cards[i])


func is_over() -> bool:
	if not R.game_over(style, cards[0]):
		return false
	return nplayers() == 1 or R.game_over(style, cards[1])


func is_in_progress() -> bool:
	return not is_over() and (not cards[0].is_empty() or not cards[1].is_empty())


func maren_turn() -> bool:
	return mode == P.MODE_MAREN and turn == 1 and not is_over()


## True when the player's dice are on the tray and can be tapped.
func is_live() -> bool:
	return dice.size() == 5 and not maren_on and not is_over() and turn == view_player()


func can_roll() -> bool:
	if is_over() or maren_on or rolls >= 3:
		return false
	return dice.is_empty() or held != 31


func _delay(seconds: float) -> float:
	return 0.0 if reduced_motion or DisplayServer.get_name() == "headless" else seconds


func _teach(step: int) -> void:
	if coach == step:
		coach = step + 1


func start_game(m: int, s: int) -> void:
	maren_on = false
	maren_reroll = false
	maren_token += 1
	if m == P.MODE_PASS and mode != P.MODE_PASS:
		names = ["Player 1", "Player 2"]
	elif m != P.MODE_PASS:
		names = ["You", P.MAREN_NAME]
	mode = m
	style = s
	pending_mode = m
	pending_style = s
	cards = [{}, {}]
	turn = 0
	round_no = 0
	dice = []
	last_dice = []
	held = 0
	rolls = 0
	undo = {}
	win_shown = false
	confirm_new = false
	note = "New game."
	persist()
	render()


# ── rolling and holding ─────────────────────────────────────────────────────
func roll() -> void:
	if not can_roll():
		return
	var rolled := _apply_roll()
	note = ""
	_teach(0)
	persist()
	render()
	tray.tumble(rolled)


## Rolls the dice (all five at the start of a turn, otherwise the unheld ones).
## Returns the indices that were rolled. Clears the undo snapshot: undo is only
## allowed before the next roll.
func _apply_roll() -> Array:
	undo = {}
	tray.reset_line()
	var rolled: Array = []
	if dice.is_empty():
		dice = R.roll(rng, 5)
		held = 0
		rolls = 1
		for i in range(5):
			rolled.append(i)
		return rolled
	var d: Array = dice.duplicate()
	for i in range(5):
		if ((held >> i) & 1) == 0:
			d[i] = rng.randi_range(1, 6)
			rolled.append(i)
	dice = d
	rolls += 1
	return rolled


func toggle_hold(i: int) -> void:
	if not is_live() or rolls < 1 or i < 0 or i > 4:
		return
	held = held ^ (1 << i)
	motion.press(tray.dice[i])
	if held != 0:
		_teach(1)
	note = ""
	persist()
	render()


# ── scoring ─────────────────────────────────────────────────────────────────
## Scores `box` for the active player. A zero asks for confirmation first.
func score_box(box: String, confirmed: bool = false) -> void:
	if not is_live():
		return
	var p := turn
	if not R.legal(style, box, dice, cards[p]):
		note = _why_not(box)
		var row := card_view.row(box)
		if row != null:
			motion.shake(row)
		render()
		return
	if R.gain(style, box, dice, cards[p]) == 0 and not confirmed:
		sheets.confirm_zero(box)
		return
	_commit(box, false)


func _why_not(box: String) -> String:
	var card: Dictionary = cards[turn]
	if card.has(box):
		return "%s is already filled." % R.box_name(box)
	if R.extra_yatzy(style, dice, card):
		var must: String = R.FACES[R.top_face(dice) - 1]
		if not card.has(must):
			return "Extra Yatzy goes in %s while that box is empty." % R.box_name(must)
		return "Extra Yatzy counts as a joker: choose a lower box."
	return "That box cannot take these dice."


func _commit(box: String, by_maren: bool) -> void:
	var p := turn
	var before: Dictionary = cards[p]
	var pts := R.gain(style, box, dice, before)
	signature_due = box == "yatzy" and R.score(style, box, dice, before) == R.YATZY
	if by_maren:
		undo = {}
	else:
		undo = {"player": p, "card": before.duplicate(), "dice": dice.duplicate(), "held": held,
			"rolls": rolls, "round": round_no}
	cards[p] = R.commit(style, box, dice, before)
	last_dice = dice.duplicate()
	note = "%s scored %s for %d." % [names[p], R.box_name(box), pts]
	dice = []
	held = 0
	rolls = 0
	round_no += 1
	if is_over():
		maren_on = false
		maren_token += 1
		_finish()
	else:
		if nplayers() == 2:
			turn = 1 - turn
		if by_maren:
			maren_on = false
	if maren_turn():
		_maren_arm()
	if not by_maren:
		_teach(2)
	persist()
	render()
	if signature_due:
		_signature()


## Takes back the last score of the player, if no roll has happened since.
func undo_last() -> void:
	if undo.is_empty():
		return
	var u := undo
	maren_on = false
	maren_reroll = false
	maren_token += 1
	var p: int = int(u["player"])
	cards[p] = u["card"]
	turn = p
	dice = u["dice"]
	held = int(u["held"])
	rolls = int(u["rolls"])
	round_no = int(u["round"])
	last_dice = []
	undo = {}
	note = "Undid that score. Choose again."
	persist()
	render()


func _finish() -> void:
	games += 1
	var t0 := total_of(0)
	var t1 := total_of(1)
	if mode == P.MODE_SOLO:
		best[style] = maxi(int(best[style]), t0)
	elif mode == P.MODE_MAREN:
		if t0 > t1:
			wins += 1
		elif t1 > t0:
			losses += 1
	note = "Game over."
	win_shown = false
	call_deferred("_ceremony")


func _ceremony() -> void:
	sheets.ceremony()


func count_up(i: int, to: int) -> void:
	if reduced_motion or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_method(_set_plate_total.bind(i), 0.0, float(to), 0.6)


func _set_plate_total(v: float, i: int) -> void:
	plate_total[i].text = str(int(v))


## Yatzy signature: the dice line up and a sun banner rises over the tray.
func _signature() -> void:
	signature_due = false
	tray.line_up()
	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", Look.box(P.SUN, 18, P.SUN_DEEP, 3, P.SHADOW, 12,
		Vector2(0, 4), Vector4(22, 10, 22, 10)))
	Look.label(banner, "YATZY · 50", f_display, 30, P.INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	fx_layer.add_child(banner)
	call_deferred("_place_banner", banner)
	motion.celebrate(fx_layer, tray.panel.get_global_rect().get_center(), [P.SUN, P.TERRACOTTA, P.SAGE, P.IVORY])
	get_tree().create_timer(SIGNATURE_S).timeout.connect(banner.queue_free)


func _place_banner(banner: Control) -> void:
	if not is_instance_valid(banner):
		return
	var center := tray.panel.get_global_rect().get_center()
	banner.global_position = center - banner.size / 2.0
	banner.pivot_offset = banner.size / 2.0
	if reduced_motion or not is_inside_tree():
		return
	banner.modulate.a = 0.0
	banner.scale = Vector2(0.6, 0.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.35)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ── Maren's turns ───────────────────────────────────────────────────────────
## Maren's turn plays one action at a time (roll, keep, reroll, score). Each action
## changes the real state at once; only the pause before the next one waits.
func _maren_arm() -> void:
	maren_on = true
	maren_reroll = false
	maren_token += 1
	_schedule(MAREN_START_S, maren_token)


func _schedule(seconds: float, token: int) -> void:
	get_tree().create_timer(_delay(seconds)).timeout.connect(_maren_tick.bind(token))


func _maren_tick(token: int) -> void:
	if token != maren_token or not maren_on:
		return
	_maren_act()


func _maren_act() -> void:
	if not maren_turn():
		maren_on = false
		render()
		return
	if dice.is_empty():
		var first := _apply_roll()
		note = "Maren rolls."
		_maren_step(first)
		return
	if maren_reroll:
		maren_reroll = false
		var again := _apply_roll()
		note = "Maren rolls the rest."
		_maren_step(again)
		return
	var keep: int = Ai.KEEP_ALL
	if rolls < 3:
		keep = Ai.choose_hold(dice, 3 - rolls, cards[1], style, rng.randi())
	if rolls >= 3 or keep == Ai.KEEP_ALL:
		_commit(Ai.choose_box(dice, cards[1], style), true)
		return
	held = keep
	maren_reroll = true
	note = "Maren keeps %s." % R.describe_kept(dice, keep)
	persist()
	render()
	_schedule(MAREN_STEP_S, maren_token)


func _maren_step(rolled: Array) -> void:
	persist()
	render()
	tray.tumble(rolled)
	_schedule(MAREN_STEP_S, maren_token)


# ── input handlers ──────────────────────────────────────────────────────────
func _on_die(i: int) -> void:
	toggle_hold(i)


func _on_box(box: String) -> void:
	var row := card_view.row(box)
	if row != null:
		motion.press(row)
	score_box(box)


func _on_roll_key() -> void:
	motion.press(roll_key)
	if is_over():
		win_shown = false
		sheets.show_summary()
		return
	roll()


func _on_undo() -> void:
	motion.press(undo_key)
	undo_last()


func _got_it() -> void:
	coach = mini(coach + 1, COACH_DONE)
	persist()
	render()


## Opens the "?" help sheet; closing it puts focus back on the "?" button.
func open_help() -> void:
	sheets.open_help(help_button)


## Fits the title on one line in `room`: the largest base size from 30 down to 18 whose
## displayed size (Larger text scales it) fits beside the "?" and Menu buttons.
func fit_title(room: float) -> void:
	title_room = room
	var k: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var base := 30
	while base > 18 and f_display.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(base * k))).x > room:
		base -= 1
	title_label.set_meta(&"_display_px", base)
	title_label.add_theme_font_size_override("font_size", int(round(base * k)))


## One sentence for "Why?": the underlined box and what it scores now.
func why_text() -> String:
	if dice.size() != 5 or is_over() or maren_on or turn != view_player():
		return ""
	var best_box := ""
	var top := 0
	for b in R.legal_boxes(style, dice, cards[turn]):
		var gain: int = R.gain(style, String(b), dice, cards[turn])
		if gain > top:
			top = gain
			best_box = String(b)
	if best_box.is_empty():
		return "Every open box scores zero with these dice, so none is underlined."
	return "%s is underlined: it scores %d now, the most of any open box." % [R.box_name(best_box), top]


func _open_menu(animate: bool = true) -> void:
	sheets.open_menu(animate)


func _close_sheets() -> void:
	sheets.close_all()


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


func replay_tips() -> void:
	coach = 0
	persist()
	render()


func set_pending_mode(m: int) -> void:
	pending_mode = m
	confirm_new = false
	sheets.open_menu(false)


func set_pending_style(s: int) -> void:
	pending_style = s
	confirm_new = false
	sheets.open_menu(false)


func rename_player(i: int, text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		clean = "Player %d" % (i + 1)
	names[i] = clean.left(P.MAX_NAME)
	persist()
	render()


func start_pending() -> void:
	if is_in_progress() and not confirm_new:
		confirm_new = true
		sheets.open_menu(false)
		return
	sheets.close_all()
	start_game(pending_mode, pending_style)


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if page == null or tray == null:
		return
	subtitle.text = "%s · %s" % [P.MODE_NAMES[mode], P.STYLE_NAMES[style]]
	var vw := get_viewport_rect().size.x
	fit_title(vw - 32.0 - scroll.get_v_scroll_bar().get_combined_minimum_size().x
		- help_button.get_combined_minimum_size().x - menu_button.get_combined_minimum_size().x - 16.0 - 4.0)
	_render_plates()
	var shown: Array = dice if not dice.is_empty() else last_dice
	tray.render(shown, held, is_live(), dice.is_empty())
	var view := view_player()
	var previews: Array = dice if (dice.size() == 5 and turn == view and not maren_on) else []
	card_view.set_style(style)
	card_view.render(cards[view], previews, is_live())
	_render_keys()
	readout.text = note if not note.is_empty() else hint()
	coach_card.visible = coach < COACH_DONE
	if coach_card.visible:
		coach_label.text = P.COACH[coach]


func _render_plates() -> void:
	for i in range(2):
		plate_box[i].visible = i < nplayers()
		if i >= nplayers():
			continue
		var active := turn == i and not is_over()
		plate_name[i].text = names[i]
		plate_total[i].text = str(total_of(i))
		plate_state[i].text = _plate_state(i, active)
		plate_box[i].add_theme_stylebox_override("panel", Look.box(P.CARD, 14,
			P.TERRACOTTA if active else P.CARD, 2 if active else 0, Color(0, 0, 0, 0), 0,
			Vector2.ZERO, Vector4(12, 8, 12, 8)))
	subtitle.text = "%s · %s" % [P.MODE_NAMES[mode], P.STYLE_NAMES[style]]


func _plate_state(i: int, active: bool) -> String:
	if is_over():
		return "Final"
	if mode == P.MODE_SOLO:
		var b := int(best[style])
		return "Best %s: %d" % [P.STYLE_NAMES[style], b] if b > 0 else "Beat your best"
	if not active:
		return "Waiting"
	if i == 1 and mode == P.MODE_MAREN:
		return "Maren is playing"
	return "Your turn" if mode == P.MODE_MAREN else "To play"


func _render_keys() -> void:
	if is_over():
		roll_key.text = "See result"
		roll_key.disabled = false
	elif maren_on:
		roll_key.text = "Maren is playing"
		roll_key.disabled = true
	elif dice.is_empty():
		roll_key.text = "Roll"
		roll_key.disabled = false
	elif rolls >= 3 or held == 31:
		roll_key.text = "Choose a box"
		roll_key.disabled = true
	else:
		roll_key.text = "Roll %d of 3" % (rolls + 1)
		roll_key.disabled = false
	undo_key.disabled = undo.is_empty()


## The one status line under the keys: where the turn stands, never a rule. Rules live
## behind the "?" button.
func hint() -> String:
	if is_over():
		return "Game over."
	if maren_on:
		return "Maren is playing."
	if dice.is_empty():
		return "%s: ready to roll." % names[turn] if mode == P.MODE_PASS else "Ready to roll."
	if rolls >= 3 or held == 31:
		return "Choose a box."
	var left := 3 - rolls
	return "%d roll%s left." % [left, "" if left == 1 else "s"]


# ── QA hooks (tools/qa_shot.gd, store capture, tests); see qa.gd ───────────
func qa_reset(seed_value: int) -> void:
	QA.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QA.play_moves(self, n)


func qa_mode(mode_name: String) -> void:
	QA.mode(self, mode_name)
