extends Control
## Farkle Table — The Dice Room. Game flow, persistence and QA hooks.
## Rules: rules.gd. Table view: table.gd. Sheets: sheets.gd. Tokens: palette.gd.
## Identity: bottle-green felt, walnut tray, ivory pip dice, brass keys. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const TableView = preload("res://scripts/table.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")

const SAVE := "user://playtest_v1.json"
const TUMBLE_S := 0.55
## The computer's turn plays as roll steps, then a banner step. Each step is at
## most 0.5 s and the whole turn is at most CPU_BUDGET_S + one step (<= 3 s).
const CPU_STEP_MAX := 0.5
const CPU_BUDGET_S := 2.5
const CPU_START_DELAY := 0.7

# ── state (persisted unless noted) ──────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var scores: Array = [0, 0]
var cpu := true
var turn := 0
var dice: Array = []
var left := 6
var mask := 0
var points := 0
var target: int = R.TARGET
var personality := 1
var show_odds := false
var note := ""
var journal: Array = []
var kept_faces: Array = []
var turns := 0
var best_turn := 0
## Solo wins against each computer opponent, indexed by personality.
var wins: Array = [0, 0, 0]
var fewest_turns := 0
var last_milestone := ""
var matches: Array = []
var coach_step := 0
var reduced_motion := false
# not persisted
var next_cpu := true
var next_target: int = R.TARGET
var confirm_reset := false
var farkle_dice: Array = []
var cpu_roll: Array = []
var roll_anim := false
var hot_pending := false
var win_shown := false
var cpu_timer_armed := false
var main_action := "roll"
var tumble_s := TUMBLE_S
## Computer turn playback (visual only; the rules resolve in _plan_cpu first).
var cpu_playing := false
var cpu_plan: Dictionary = {}
var cpu_kept: Array = []
var cpu_gain := 0
var cpu_tween: Tween

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var table: TableView
var sheets: SheetsView
var page: VBoxContainer
var margin_box: MarginContainer
var scroll: ScrollContainer
var f_display: Font
var f_serif: Font
var f_ui: Font
var f_ui_bold: Font
var subtitle: Label
var count_tweens: Array = [null, null]
var fx_layer: Control
var sheet_layer: Control

## The table's dice, exposed for tests and the motion stagger.
var slots: Array:
	get:
		return table.slots


func _ready() -> void:
	motion.owner = self
	rng.randomize()
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	render()
	Display.watch(self)
	get_viewport().size_changed.connect(table.layout)
	table.layout()
	if cpu_turn() and not done():
		_schedule_cpu()
	if not reduced_motion:
		motion.stagger_in(table.visible_slots())


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 700, {}, {"lnum": 1, "tnum": 1})
	f_serif = Look.font(P.FONT_DISPLAY, 500, {}, {"lnum": 1})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	if s.is_empty():
		coach_step = 0
		return
	if R.valid_save(s):
		scores = [int(s["scores"][0]), int(s["scores"][1])]
		turn = int(s["turn"])
		cpu = s["cpu"]
		if s.get("target") in R.TARGETS:
			target = int(s["target"])
		if s.get("personality") in [0, 1, 2]:
			personality = int(s["personality"])
		show_odds = s.get("odds", false) == true
		if R.valid_round(s) and not (cpu and turn == 1):
			left = int(s["left"])
			mask = int(s["mask"])
			points = int(s["points"])
			dice = _valid_faces(s["dice"])
	kept_faces = _valid_faces(s.get("kept_faces", []))
	turns = _count(s.get("turns"), 0, 100000)
	best_turn = _count(s.get("best_turn"), 0, 100000)
	# Records are optional: saves from before they existed load with none.
	if s.get("wins") is Array and s["wins"].size() == 3:
		wins = [_count(s["wins"][0], 0, 100000), _count(s["wins"][1], 0, 100000), _count(s["wins"][2], 0, 100000)]
	fewest_turns = _count(s.get("fewest_turns"), 0, 100000)
	if s.get("journal") is Array:
		for line in s["journal"].slice(-8):
			if line is String and line.length() <= 120:
				journal.append(line)
	if s.get("matches") is Array:
		for line in s["matches"].slice(0, 5):
			if line is String and line.length() <= 160:
				matches.append(line)
	if s.get("note") is String and s["note"].length() < 300:
		note = s["note"]
	coach_step = _count(s.get("coach"), 0, P.COACH.size())
	reduced_motion = s.get("reduced_motion", false) == true


func _count(v: Variant, lo: int, hi: int) -> int:
	if (v is int or v is float) and v == int(v):
		return clampi(int(v), lo, hi)
	return lo


func _valid_faces(v: Variant) -> Array:
	var out: Array = []
	if not v is Array:
		return out
	for x in v:
		if not (x is int or x is float) or x != int(x) or x < 1 or x > 6:
			return []
		out.append(int(x))
	return out


func persist() -> void:
	save_data({"scores": scores, "turn": turn, "cpu": cpu, "left": left, "dice": dice, "mask": mask,
		"points": points, "target": target, "personality": personality, "odds": show_odds,
		"journal": journal, "note": note, "kept_faces": kept_faces, "turns": turns,
		"best_turn": best_turn, "matches": matches, "coach": coach_step, "reduced_motion": reduced_motion,
		"wins": wins, "fewest_turns": fewest_turns})


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


## JSON parses every number as a float, and Godot's `in` is type-strict, so
## integer fields are normalised here before the rules validate them.
func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	var s: Dictionary = v["state"]
	for k in ["turn", "left", "mask", "points", "personality", "target"]:
		if (s.get(k) is float) and s[k] == int(s[k]):
			s[k] = int(s[k])
	for k in ["scores", "dice"]:
		if s.get(k) is Array:
			var fixed: Array = []
			for x in s[k]:
				fixed.append(int(x) if (x is float and x == int(x)) else x)
			s[k] = fixed
	return s


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.BLACK, 0.07, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin_box = MarginContainer.new()
	margin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.add_theme_constant_override("margin_top", 10)
	margin_box.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin_box)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.add_child(page)
	SafeArea.attach(scroll)
	table = TableView.new(self)
	_build_header()
	table.build(page)
	fx_layer = _layer()
	sheet_layer = _layer()
	sheets = SheetsView.new(self)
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
	var title := Look.label(head, "Farkle Table", f_display, 30, P.IVORY)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.accessibility_name = "Farkle Table, The Dice Room"
	var menu_btn := table.btn(head, "Menu", _open_menu, "plain", false, 18)
	menu_btn.custom_minimum_size = Vector2(96, 52)
	menu_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	subtitle = Look.label(page, "", f_ui, 16, P.CHALK)


# ── game flow ───────────────────────────────────────────────────────────────
func done() -> bool:
	return scores[0] >= target or scores[1] >= target


func cpu_turn() -> bool:
	return cpu and turn == 1


## True when the player's dice are on the felt and can be tapped.
func is_live() -> bool:
	return not dice.is_empty() and not cpu_turn() and not done()


func player_name(i: int) -> String:
	if not cpu:
		return "Player %d" % (i + 1)
	return "You" if i == 0 else P.OPPONENTS[personality]


func restart(v: bool) -> void:
	stop_cpu()
	scores = [0, 0]
	cpu = v
	turn = 0
	dice.clear()
	kept_faces.clear()
	left = 6
	mask = 0
	points = 0
	turns = 0
	journal.clear()
	farkle_dice.clear()
	cpu_roll.clear()
	win_shown = false
	confirm_reset = false
	# Records (wins, fewest_turns, best_turn, matches) are kept across tables.
	last_milestone = ""
	note = "New table. Roll six dice to begin."
	persist()
	render()


func play_again() -> void:
	sheets.close_all()
	restart(cpu)


func random_dice(n: int) -> Array:
	var a: Array = []
	for i in range(n):
		a.append(rng.randi_range(1, 6))
	return a


func roll() -> void:
	if done() or not dice.is_empty() or cpu_turn():
		return
	note = ""
	_resolve_roll(random_dice(left))


func _resolve_roll(new_dice: Array) -> void:
	farkle_dice.clear()
	cpu_roll.clear()
	dice = new_dice
	mask = 0
	if table != null:
		table.advice_on = false
	roll_anim = true
	_teach(0)
	if not R.has_score(dice):
		var lost := points
		farkle_dice = dice.duplicate()
		var msg := R.farkle_text(dice.size(), lost, P.fmt(lost))
		end_turn(0, msg)
		motion.shake(table.felt_area, 5.0)
	else:
		persist()
	render()


func pick(i: int) -> void:
	if i < 0 or i >= dice.size() or done() or cpu_turn():
		return
	mask ^= 1 << i
	note = ""
	if R.score(R.subset(dice, mask)) > 0:
		_teach(1)
	persist()
	render()


func keep(bank: bool) -> void:
	var a := R.subset(dice, mask)
	var p := R.score(a)
	if p == 0 or done() or cpu_turn():
		return
	points += p
	kept_faces.append_array(a)
	_teach(2)
	if bank:
		end_turn(points, "Banked %s." % P.fmt(points))
		render()
		return
	left = R.remaining(dice.size(), a.size())
	dice.clear()
	mask = 0
	if left == 6:
		kept_faces.clear()
		hot_pending = true
		note = "Hot dice! All six are back in play."
	else:
		note = "Kept %s. Rolling %d more." % [P.fmt(p), left]
	persist()
	render()


func keep_and_roll() -> void:
	keep(false)
	if dice.is_empty() and not done() and not cpu_turn():
		_resolve_roll(random_dice(left))


func bank_selected() -> void:
	if dice.is_empty():
		bank_kept()
	else:
		keep(true)


func bank_kept() -> void:
	if done() or cpu_turn() or not dice.is_empty() or points <= 0:
		return
	end_turn(points, "Banked %s." % P.fmt(points))
	render()


func end_turn(p: int, message: String) -> void:
	var who := player_name(turn)
	var before: int = scores[turn]
	scores[turn] += p
	turns += 1
	if p > best_turn and not cpu_turn():
		best_turn = p
	journal.append("%s · %s" % [who, ("+" + P.fmt(p)) if p > 0 else "Farkle"])
	while journal.size() > 8:
		journal.pop_front()
	dice.clear()
	kept_faces.clear()
	points = 0
	mask = 0
	left = 6
	note = message
	if p > 0:
		_count_up(turn, before, scores[turn])
	if done():
		var w := turn
		note = "%s won the table." % player_name(w)
		matches.push_front("%s · %s to %s · %d turns" % [player_name(w), P.fmt(scores[w]), P.fmt(scores[1 - w]), turns])
		while matches.size() > 5:
			matches.pop_back()
		if cpu and w == 0:
			wins[personality] += 1
			if fewest_turns == 0 or turns < fewest_turns:
				fewest_turns = turns
			last_milestone = R.milestone(wins[0] + wins[1] + wins[2])
		else:
			last_milestone = ""
		call_deferred("_ceremony")
	else:
		turn = 1 - turn
	persist()
	if cpu_turn() and not done():
		_schedule_cpu()


# ── computer turn ───────────────────────────────────────────────────────────
## Resolves the whole computer turn with the same rules and random draws as
## before: one entry per roll (dice, kept dice, gain), then the outcome text.
func _plan_cpu() -> Dictionary:
	var p := 0
	var n := 6
	var rolls: Array = []
	for i in range(100):
		var d := random_dice(n)
		var b := R.best(d)
		if b["score"] == 0:
			rolls.append({"dice": d, "keep": [], "held": [], "gain": 0, "hot": false})
			return {"rolls": rolls, "points": 0,
				"msg": "%s rolled %s and farkled." % [player_name(1), _dice_text(d)]}
		p += b["score"]
		var kept := R.subset(d, b["mask"])
		var held: Array = []
		for j in d.size():
			if b["mask"] & (1 << j):
				held.append(j)
		n = R.remaining(n, kept.size())
		rolls.append({"dice": d, "keep": kept, "held": held, "gain": b["score"], "hot": n == 6})
		if p >= R.bank_threshold(personality, n, target - scores[1]):
			break
	return {"rolls": rolls, "points": p, "msg": "%s banked %s." % [player_name(1), P.fmt(p)]}


func _schedule_cpu() -> void:
	if cpu_timer_armed or not is_inside_tree():
		return
	cpu_timer_armed = true
	var t := get_tree().create_timer(0.0 if reduced_motion else CPU_START_DELAY)
	t.timeout.connect(_on_cpu_timer)


func _on_cpu_timer() -> void:
	cpu_timer_armed = false
	if cpu_turn() and not done():
		_start_cpu()


## Starts the computer's turn as a visible sequence. Reduce motion plays it at once.
func _start_cpu() -> void:
	if cpu_playing or not cpu_turn() or done():
		return
	if reduced_motion:
		opponent()
		return
	cpu_plan = _plan_cpu()
	var rolls: Array = cpu_plan["rolls"]
	var step := minf(CPU_STEP_MAX, CPU_BUDGET_S / rolls.size())
	cpu_playing = true
	cpu_kept.clear()
	cpu_gain = 0
	farkle_dice.clear()
	tumble_s = minf(TUMBLE_S, step * 0.6)
	cpu_tween = create_tween()
	for k in rolls.size():
		cpu_tween.tween_callback(_cpu_show.bind(k))
		cpu_tween.tween_interval(step * 0.5)
		cpu_tween.tween_callback(_cpu_lift.bind(k))
		cpu_tween.tween_interval(step * 0.5)
	cpu_tween.tween_callback(_cpu_banner)
	cpu_tween.tween_interval(step)
	cpu_tween.tween_callback(_cpu_finish)


func _cpu_show(k: int) -> void:
	if not cpu_playing:
		return
	var roll: Dictionary = cpu_plan["rolls"][k]
	table.stop_lift()
	cpu_roll = roll["dice"]
	roll_anim = true
	note = "%s rolls %d dice." % [player_name(1), (roll["dice"] as Array).size()]
	render()


func _cpu_lift(k: int) -> void:
	if not cpu_playing:
		return
	var roll: Dictionary = cpu_plan["rolls"][k]
	var kept: Array = roll["keep"]
	if kept.is_empty():
		return
	cpu_kept.append_array(kept)
	if roll["hot"]:
		cpu_kept.clear()
	cpu_gain += int(roll["gain"])
	note = "%s sets aside %s." % [player_name(1), P.fmt(int(roll["gain"]))]
	table.lift(roll["held"])
	render()


func _cpu_banner() -> void:
	if not cpu_playing:
		return
	note = cpu_plan["msg"]
	render()


func _cpu_finish() -> void:
	if not cpu_playing:
		return
	var plan := cpu_plan
	_clear_cpu_playback()
	end_turn(int(plan["points"]), String(plan["msg"]))
	render()


## "Finish their turn": applies the computer's turn at once.
func opponent() -> void:
	if cpu_playing:
		var plan := cpu_plan
		if cpu_tween != null:
			cpu_tween.kill()
		_clear_cpu_playback()
		end_turn(int(plan["points"]), String(plan["msg"]))
		render()
		return
	if not cpu_turn() or done():
		return
	var resolved := _plan_cpu()
	farkle_dice.clear()
	end_turn(int(resolved["points"]), String(resolved["msg"]))
	render()


func stop_cpu() -> void:
	if cpu_tween != null:
		cpu_tween.kill()
	_clear_cpu_playback()


func _clear_cpu_playback() -> void:
	cpu_tween = null
	cpu_playing = false
	cpu_plan = {}
	cpu_kept.clear()
	cpu_gain = 0
	tumble_s = TUMBLE_S
	table.stop_lift()


func _dice_text(d: Array) -> String:
	var parts := PackedStringArray()
	for v in d:
		parts.append(str(v))
	return ", ".join(parts)


func _teach(step: int) -> void:
	if coach_step == step:
		coach_step += 1


func _got_it() -> void:
	coach_step = mini(coach_step + 1, P.COACH.size())
	persist()
	render()


func _count_up(i: int, from: int, to: int) -> void:
	if reduced_motion or not is_inside_tree() or from == to:
		return
	var tw := create_tween()
	count_tweens[i] = tw
	tw.tween_method(_set_count.bind(i), float(from), float(to), 0.6)
	tw.tween_callback(_count_done.bind(i))


func _set_count(v: float, i: int) -> void:
	table.plaque_score[i].text = P.fmt(int(v))


func _count_done(i: int) -> void:
	count_tweens[i] = null
	table.plaque_score[i].text = P.fmt(scores[i])


func _on_die(i: int) -> void:
	if i >= dice.size() or done() or cpu_turn():
		return
	motion.press(slots[i])
	pick(i)


func _on_main_key() -> void:
	motion.press(table.key_main)
	match main_action:
		"roll":
			roll()
		"keep_roll":
			keep_and_roll()
		"cpu":
			opponent()
		"again":
			play_again()


func _on_side_key() -> void:
	motion.press(table.key_side)
	bank_selected()


## Plain hint line shown when there is no note.
func hint() -> String:
	if done():
		return "Table complete."
	if cpu_turn():
		return "%s is taking a turn." % player_name(1)
	if dice.is_empty():
		return "Roll %d dice." % left
	var p := R.score(R.subset(dice, mask))
	if p == 0:
		return "Tap scoring dice to set them aside."
	var n := R.remaining(dice.size(), R.subset(dice, mask).size())
	return "Roll %d more to push your luck, or bank %s." % [n, P.fmt(points + p)]


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if page == null or table == null:
		return
	subtitle.text = "%s · race to %s" % ["Solo" if cpu else "Two players", P.fmt(target)]
	table.render()


# ── sheets (delegates kept for the tests and the ceremony timer) ─────────────
func _open_menu(animate: bool = true) -> void:
	sheets.open_menu(animate)


func _close_sheets() -> void:
	sheets.close_all()


func _ceremony() -> void:
	sheets.ceremony()


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	rng.seed = seed_value
	restart(true)
	coach_step = P.COACH.size()
	persist()
	render()


func qa_play_moves(n: int) -> void:
	for k in n:
		if done():
			break
		if cpu_turn():
			opponent()
		elif dice.is_empty():
			roll()
		elif mask == 0:
			var best := R.best(dice)
			for i in dice.size():
				if best["mask"] & (1 << i):
					pick(i)
		else:
			keep_and_roll()


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(3)
			qa_play_moves(2)
		"win", "solved":
			qa_reset(7)
			# A believable quick match: 13 alternating turns, the player reaches 3,000 on turn 13.
			_stage_finished_match(3000, [350, 0, 500, 200, 450, 300, 1250], [250, 400, 0, 550, 300, 500])
		"cpu":
			# The player banks 100, so the computer's turn plays out on the felt.
			qa_reset(5)
			dice = [1, 5, 2, 3, 4, 6]
			mask = 1
			keep(true)
		"farkle":
			# Two players, so the next turn waits for a tap instead of auto-playing.
			qa_reset(11)
			cpu = false
			restart(false)
			coach_step = P.COACH.size()
			points = 300
			_resolve_roll([2, 3, 4, 6, 2, 3])
		"menu":
			qa_reset(9)
			qa_play_moves(2)
			_open_menu(false)


## Sets a finished match directly from per-turn banks (player first, then the
## computer), so the win card and history read like a real table.
func _stage_finished_match(to: int, mine: Array, theirs: Array) -> void:
	target = to
	scores = [0, 0]
	best_turn = 0
	journal.clear()
	for k in maxi(mine.size(), theirs.size()):
		if k < mine.size():
			scores[0] += mine[k]
			best_turn = maxi(best_turn, mine[k])
			journal.append("You · +%s" % P.fmt(mine[k]))
		if k < theirs.size():
			scores[1] += theirs[k]
			best_turn = maxi(best_turn, theirs[k])
			journal.append("%s · +%s" % [player_name(1), P.fmt(theirs[k])])
	while journal.size() > 8:
		journal.pop_front()
	turns = mine.size() + theirs.size()
	turn = 0
	dice.clear()
	kept_faces.clear()
	points = 0
	mask = 0
	left = 6
	note = "You won the table."
	matches.push_front("You · %s to %s · %d turns" % [P.fmt(scores[0]), P.fmt(scores[1]), turns])
	while matches.size() > 5:
		matches.pop_back()
	persist()
	render()
	call_deferred("_ceremony")
