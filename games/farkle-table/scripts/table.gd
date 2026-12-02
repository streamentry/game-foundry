extends RefCounted
## Table view for Farkle Table: scoreboard, keep tray, felt dice, readout, coach
## strip and action keys. It draws the state owned by `g` (main.gd) and never
## changes rules or flow. Layout and motion follow ../DESIGN.md.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")

var g: Control
var f_display: Font
var f_serif: Font
var f_ui: Font
var f_ui_bold: Font
var plaques: Array = []
var plaque_name: Array = []
var plaque_state: Array = []
var plaque_score: Array = []
var plaque_bar: Array = []
var tray_dice: Array = []
var tray_empty: Label
var tray_total: Label
var felt_area: Control
var slots: Array = []
var farkle_tag: PanelContainer
var readout: Label
var readout_detail: Label
var odds_label: Label
var ask_key: Button
var advice_label: Label
var advice_on := false
var narration: Label
var coach_card: PanelContainer
var coach_label: Label
var coach_ok: Button
var key_main: Button
var key_side: Button
var lift_tw: Tween


func _init(owner: Control) -> void:
	g = owner


func build(page: VBoxContainer) -> void:
	f_display = g.f_display
	f_serif = g.f_serif
	f_ui = g.f_ui
	f_ui_bold = g.f_ui_bold
	_build_scoreboard(page)
	_build_tray(page)
	_build_felt(page)
	_build_readout(page)
	_build_coach(page)
	_build_keys(page)


func visible_slots() -> Array:
	var out: Array = []
	for d in slots:
		if d.visible:
			out.append(d)
	return out


# ── build ───────────────────────────────────────────────────────────────────
func _build_scoreboard(page: VBoxContainer) -> void:
	var board := HBoxContainer.new()
	board.add_theme_constant_override("separation", 10)
	page.add_child(board)
	for i in 2:
		var plaque := PanelContainer.new()
		plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		board.add_child(plaque)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		plaque.add_child(v)
		plaque_name.append(Look.label(v, "", f_ui_bold, 18, P.IVORY))
		plaque_state.append(Look.label(v, "", f_ui, 16, P.CHALK))
		plaque_score.append(Look.label(v, "0", f_display, 40, P.IVORY, HORIZONTAL_ALIGNMENT_LEFT, false))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 8)
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", Look.box(P.FELT, 4, Color(0, 0, 0, 0), 0))
		bar.add_theme_stylebox_override("fill", Look.box(P.BRASS, 4, Color(0, 0, 0, 0), 0))
		v.add_child(bar)
		plaque_bar.append(bar)
		plaques.append(plaque)


func _build_tray(page: VBoxContainer) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.box(P.WALNUT, 14, P.WALNUT_DARK, 4, P.SHADOW, 6, Vector2(0, 3), Vector4(12, 8, 12, 8)))
	page.add_child(frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	frame.add_child(row)
	var set_aside := HBoxContainer.new()
	set_aside.add_theme_constant_override("separation", 5)
	set_aside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_aside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(set_aside)
	var look := {"face": P.IVORY, "pip": P.PIP, "edge": Color(0, 0, 0, 0.3), "held_ring": P.BRASS, "radius": 8}
	for i in 6:
		var t := DieFace.new()
		t.setup(1, look)
		t.custom_minimum_size = Vector2(32, 32)
		t.focus_mode = Control.FOCUS_NONE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.disabled = true
		t.held = true
		t.visible = false
		set_aside.add_child(t)
		tray_dice.append(t)
	tray_empty = Look.label(set_aside, "Nothing set aside yet.", f_ui, 16, P.CHALK)
	var total := VBoxContainer.new()
	total.alignment = BoxContainer.ALIGNMENT_CENTER
	total.custom_minimum_size = Vector2(112, 0)
	total.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(total)
	Look.label(total, "Turn total", f_ui_bold, 16, P.CHALK, HORIZONTAL_ALIGNMENT_RIGHT)
	tray_total = Look.label(total, "0", f_display, 26, P.IVORY, HORIZONTAL_ALIGNMENT_RIGHT, false)


func _build_felt(page: VBoxContainer) -> void:
	felt_area = Control.new()
	felt_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	felt_area.custom_minimum_size = Vector2(0, 220)
	page.add_child(felt_area)
	var look := {"face": P.IVORY, "pip": P.PIP, "edge": Color(0, 0, 0, 0.3), "held_ring": P.BRASS,
		"scoring": P.BRASS, "radius": 16}
	for i in 6:
		var d := DieFace.new()
		d.setup(P.REST_FACES[i], look)
		d.offset_transform_enabled = true
		d.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		d.pressed.connect(g._on_die.bind(i))
		felt_area.add_child(d)
		slots.append(d)
	farkle_tag = PanelContainer.new()
	farkle_tag.add_theme_stylebox_override("panel", Look.box(P.EMBER_PLATE, 12, P.EMBER, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(18, 6, 18, 6)))
	farkle_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	farkle_tag.visible = false
	felt_area.add_child(farkle_tag)
	var tag := Look.label(farkle_tag, "FARKLE", f_display, 40, P.EMBER, HORIZONTAL_ALIGNMENT_CENTER, false)
	tag.accessibility_name = "Farkle"


func _build_readout(page: VBoxContainer) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	page.add_child(box)
	readout = Look.label(box, "", f_display, 26, P.IVORY, HORIZONTAL_ALIGNMENT_LEFT, false)
	readout_detail = Look.label(box, "", f_ui, 17, P.CHALK)
	odds_label = Look.label(box, "", f_ui, 17, P.CHALK)
	ask_key = btn(box, "Ask the table", _on_ask, "plain", false, 18)
	ask_key.custom_minimum_size.y = maxf(ask_key.custom_minimum_size.y, 48.0)
	ask_key.visible = false
	advice_label = Look.label(box, "", f_ui, 17, P.CHALK)
	advice_label.visible = false
	narration = Look.label(box, "", f_serif, 21, P.IVORY)


func _build_coach(page: VBoxContainer) -> void:
	coach_card = PanelContainer.new()
	coach_card.add_theme_stylebox_override("panel", Look.box(P.IVORY, 14, P.BRASS_EDGE, 2, P.SHADOW, 8, Vector2(0, 3), Vector4(14, 10, 10, 10)))
	page.add_child(coach_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	coach_card.add_child(row)
	coach_label = Look.label(row, "", f_ui, 18, P.PIP)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_ok = btn(row, "Got it", g._got_it, "dark", false, 17)
	coach_ok.custom_minimum_size = Vector2(96, 48)
	coach_ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	coach_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_keys(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	key_main = btn(row, "Roll", g._on_main_key, "primary", false, 22)
	key_main.custom_minimum_size = Vector2(0, 64)
	key_main.size_flags_stretch_ratio = 1.25
	key_side = btn(row, "Bank", g._on_side_key, "ivory", false, 20)
	key_side.custom_minimum_size = Vector2(0, 64)
	key_side.size_flags_stretch_ratio = 1.0


## Places the dice, the tray and the farkle tag for the current viewport.
func layout() -> void:
	if felt_area == null:
		return
	var vw: float = g.get_viewport_rect().size.x
	var vh: float = g.get_viewport_rect().size.y
	var side: float = maxf(18.0, (vw - 520.0) / 2.0)
	var margin: MarginContainer = g.margin_box
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	var w: float = minf(vw, 520.0) - side * 2.0
	var die: float = clampf(minf((w - 24.0) / 3.0 - 8.0, 88.0), 76.0, 88.0)
	var cell_w: float = w / 3.0
	var cell_h: float = die + 14.0
	felt_area.custom_minimum_size = Vector2(0, cell_h * 2.0 + 10.0 + maxf(0.0, (vh - 800.0) * 0.1))
	for i in slots.size():
		var col: int = i % 3
		var row: int = i / 3
		var centre: Vector2 = Vector2(cell_w * (col + 0.5), cell_h * (row + 0.5) + 4.0) + P.JITTER[i]
		var d: DieFace = slots[i]
		d.custom_minimum_size = Vector2(die, die)
		d.size = Vector2(die, die)
		d.position = centre - Vector2(die, die) / 2.0
	var tag_size: Vector2 = farkle_tag.get_combined_minimum_size()
	farkle_tag.size = tag_size
	farkle_tag.position = Vector2(w / 2.0, felt_area.custom_minimum_size.y / 2.0) - tag_size / 2.0


# ── buttons ─────────────────────────────────────────────────────────────────
func btn(parent: Node, text: String, cb: Callable, kind: String = "plain", marked: bool = false, pt: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(48, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_btn(b, "primary" if marked else kind, pt)
	b.pressed.connect(_pressed.bind(b, cb))
	parent.add_child(b)
	return b


func _pressed(b: Button, cb: Callable) -> void:
	g.motion.press(b)
	cb.call()


func style_btn(b: Button, kind: String, pt: int) -> void:
	var fill := P.BRASS
	var edge := P.BRASS_EDGE
	var ink := P.PIP
	match kind:
		"ivory":
			fill = P.IVORY
			edge = Color("#B9A77E")
		"plain":
			fill = P.FELT_DEEP
			edge = P.CHALK.darkened(0.45)
			ink = P.IVORY
		"dark":
			fill = P.FELT_DEEP
			edge = P.FELT
			ink = P.IVORY
	Look.dress(b, {
		"normal": Look.key(fill, 14, edge, 3),
		"hover": Look.key(fill.lightened(0.08), 14, edge, 3),
		"pressed": Look.box(fill.darkened(0.08), 14, edge, 1),
		"disabled": Look.box(P.FELT_DEEP.darkened(0.2), 14, P.CHALK.darkened(0.5), 1),
		"focus": Look.focus_ring(P.IVORY, 14),
		"ink": ink,
		"ink_disabled": P.CHALK.darkened(0.25),
	}, f_ui_bold, pt)


# ── computer-turn presentation ──────────────────────────────────────────────
## Kept dice of the computer's roll fade upward toward the tray. Visual only.
func lift(indices: Array) -> void:
	stop_lift()
	lift_tw = g.create_tween()
	lift_tw.set_parallel(true)
	for i in indices:
		var d: DieFace = slots[i]
		d.held = true
		lift_tw.tween_property(d, "offset_transform_position", Vector2(0, -40), 0.25) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		lift_tw.tween_property(d, "modulate:a", 0.0, 0.25)


## Ends any lift and puts every felt die back at rest.
func stop_lift() -> void:
	if lift_tw != null:
		lift_tw.kill()
	lift_tw = null
	for d in slots:
		(d as DieFace).offset_transform_position = Vector2.ZERO
		(d as DieFace).modulate = Color.WHITE


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	_render_scoreboard()
	_render_tray()
	_render_felt()
	_render_readout()
	_render_coach()
	_render_keys()
	narration.text = g.note if g.note != "" else g.hint()


func _render_scoreboard() -> void:
	var target: int = g.target
	var done: bool = g.done()
	for i in 2:
		var is_turn: bool = g.turn == i and not done
		var won: bool = done and g.scores[i] >= target
		var accent: bool = is_turn or won
		plaques[i].add_theme_stylebox_override("panel", Look.box(P.FELT_DEEP, 14,
			P.BRASS if accent else P.WALNUT, 4 if is_turn else 2,
			P.SHADOW if is_turn else Color(0, 0, 0, 0), 10 if is_turn else 0, Vector2(0, 4), Vector4(12, 10, 12, 10)))
		plaque_name[i].text = g.player_name(i)
		var status := "Waiting"
		if won:
			status = "Won the table"
		elif is_turn:
			status = "Your turn" if (g.cpu and i == 0) else ("Their turn" if g.cpu else "Playing now")
		elif g.cpu and i == 1:
			status = P.TEMPERAMENTS[g.personality]
		plaque_state[i].text = status
		plaque_state[i].add_theme_color_override("font_color", P.BRASS if accent else P.CHALK)
		plaque_bar[i].max_value = target
		plaque_bar[i].value = mini(g.scores[i], target)
		if g.count_tweens[i] == null:
			plaque_score[i].text = P.fmt(g.scores[i])


func _render_tray() -> void:
	var faces: Array = g.cpu_kept if g.cpu_playing else g.kept_faces
	for i in tray_dice.size():
		var t: DieFace = tray_dice[i]
		t.visible = i < faces.size()
		if t.visible:
			t.set_value(faces[i])
	tray_empty.visible = faces.is_empty()
	tray_total.text = P.fmt(g.cpu_gain if g.cpu_playing else g.points)


func _render_felt() -> void:
	var live: bool = g.is_live()
	var farkle_dice: Array = g.farkle_dice
	var cpu_roll: Array = g.cpu_roll
	var shown: Array = []
	if live:
		shown = g.dice
	elif g.cpu_turn() and not cpu_roll.is_empty():
		shown = cpu_roll
	elif not farkle_dice.is_empty():
		shown = farkle_dice
	else:
		shown = P.REST_FACES.slice(0, 6 if g.done() else clampi(g.left, 1, 6))
	var flags: Array = _scoring_flags(g.dice) if live else []
	var farkled: bool = not farkle_dice.is_empty() and not live and not g.cpu_turn()
	var mask: int = g.mask
	for i in slots.size():
		var d: DieFace = slots[i]
		d.visible = i < shown.size()
		if not d.visible:
			continue
		d.reduced_motion = g.reduced_motion
		d.set_value(shown[i])
		d.held = live and (mask & (1 << i)) != 0
		d.scoring = live and i < flags.size() and flags[i] and not d.held
		d.disabled = not live
		d.modulate = Color(0.6, 0.6, 0.6) if farkled else Color.WHITE
	farkle_tag.visible = farkled
	if g.roll_anim:
		g.roll_anim = false
		for i in shown.size():
			(slots[i] as DieFace).tumble(shown[i], g.tumble_s, i * 0.04)
	if g.hot_pending:
		g.hot_pending = false
		g.motion.sweep(visible_slots())


func _render_readout() -> void:
	var live: bool = g.is_live()
	var chosen: Array = R.subset(g.dice, g.mask) if live else []
	var pending: int = R.score(chosen)
	if g.done():
		readout.text = "Table complete"
		readout_detail.text = ""
	elif g.cpu_turn():
		readout.text = "%s is rolling" % g.player_name(1)
		readout_detail.text = "Their dice are on the felt."
	elif not live:
		readout.text = "Ready for %d dice" % g.left
		readout_detail.text = ""
	else:
		readout.text = "Selected: %s points" % P.fmt(pending)
		readout_detail.text = describe(chosen)
	odds_label.visible = g.show_odds and not g.done() and not g.cpu_turn()
	if odds_label.visible:
		if live and pending > 0:
			var n: int = R.remaining(g.dice.size(), chosen.size())
			odds_label.text = "Keeping these leaves %d dice · %.1f%% no-score risk." % [n, 100 * R.bust_probability(n)]
		elif not live:
			odds_label.text = "Next roll: %.1f%% chance of no scoring dice." % (100 * R.bust_probability(g.left))
		else:
			odds_label.visible = false
	if not live:
		advice_on = false
	ask_key.visible = live and not g.done() and not g.cpu_turn()
	advice_label.visible = ask_key.visible and advice_on
	if advice_label.visible:
		advice_label.text = R.advise(g.dice, g.points, g.target - g.scores[g.turn])["text"]


## Shows the optional advice line. The advice never selects dice or banks.
func _on_ask() -> void:
	advice_on = true
	render()


func _render_coach() -> void:
	var coaching: bool = g.coach_step < P.COACH.size() and not g.done()
	coach_card.visible = coaching
	coach_label.text = P.COACH[g.coach_step] if coaching else ""


func _render_keys() -> void:
	var live: bool = g.is_live()
	var pending: int = R.score(R.subset(g.dice, g.mask)) if live else 0
	key_side.visible = not g.done() and not g.cpu_turn()
	key_main.disabled = false
	key_side.disabled = false
	if g.done():
		g.main_action = "again"
		key_main.text = "Play again"
		style_btn(key_main, "primary", 22)
	elif g.cpu_turn():
		g.main_action = "cpu"
		key_main.text = "Finish their turn"
		style_btn(key_main, "plain", 20)
	elif not live:
		g.main_action = "roll"
		key_main.text = "Roll %d dice" % g.left
		style_btn(key_main, "primary", 22)
		key_side.text = ("Bank %s" % P.fmt(g.points)) if g.points > 0 else "Bank"
		key_side.disabled = g.points <= 0
	else:
		g.main_action = "keep_roll"
		key_main.text = "Keep & roll"
		style_btn(key_main, "primary" if pending > 0 else "plain", 22)
		key_main.disabled = pending <= 0
		key_side.text = "Bank %s" % P.fmt(g.points + pending)
		key_side.disabled = pending <= 0
	style_btn(key_side, "ivory", 20)


# ── selection helpers ───────────────────────────────────────────────────────
func _scoring_flags(a: Array) -> Array:
	var flags: Array = []
	for i in a.size():
		flags.append(false)
	for m in range(1, 1 << a.size()):
		if R.score(R.subset(a, m)) > 0:
			for i in a.size():
				if m & (1 << i):
					flags[i] = true
	return flags


## Plain-language breakdown of the selected dice, e.g. "three 4s = 400 + a 5 = 50".
func describe(chosen: Array) -> String:
	if chosen.is_empty():
		return "Tap scoring dice to set them aside."
	if R.score(chosen) == 0:
		return "Every selected die must score."
	if chosen.size() == 6 and R.score(chosen) == 1500:
		return R.explain(chosen)
	var counts := [0, 0, 0, 0, 0, 0, 0]
	for v in chosen:
		counts[v] += 1
	var parts: Array[String] = []
	for d in range(1, 7):
		var n: int = counts[d]
		if n == 0:
			continue
		var triple_value := 1000 if d == 1 else d * 100
		if n >= 3:
			parts.append("%s %ss = %s" % [P.WORDS[n], d, P.fmt(triple_value * (n - 2))])
		elif d == 1 or d == 5:
			var each := 100 if d == 1 else 50
			var what := ("a %d" % d) if n == 1 else ("%s %ss" % [P.WORDS[n], d])
			parts.append("%s = %s" % [what, P.fmt(n * each)])
	return " + ".join(parts)
