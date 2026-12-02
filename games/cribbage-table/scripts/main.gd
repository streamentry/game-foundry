extends Control
## Cribbage Table: presentation and flow. Rules live in rules.gd (frozen).
## Identity: honey-maple board on a cabin table, cream cards. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const PegBoard = preload("res://scripts/board.gd")
const CountLines = preload("res://scripts/count_lines.gd")
const TableLayout = preload("res://scripts/table.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Advice = preload("res://scripts/advice.gd")

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const TABLE := Color("#3B2A20")
const ON_TABLE := Color("#F3E6D3")
const MAPLE := Color("#E5BE86")
const MAPLE_DEEP := Color("#B98B52")
const CREAM := Color("#FFFBF2")
const INK := Color("#2A1E17")
const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const GOLD := Color("#E8B04A")
const GOLD_EDGE := Color("#9C6A1C")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#6B4A33")
const SHADOW := Color(0, 0, 0, 0.4)

const SAVE := "user://playtest_v1.json"
const GOAL := 121
const COUNT_STEP_S := 1.2
const CPU_REVEAL_S := 0.6
const COACH := [
	"Choose two cards for the crib. It belongs to the dealer this hand.",
	"Play cards without going past 31. Fifteen or 31 scores two.",
	"Every point is counted for you. Watch your peg move.",
]
# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0]
var dealer := 0
var hands: Array = [[], []]
var kept: Array = [[], []]
var crib: Array = []
var starter := -1
var stock: Array = []
var selected: Array = []
var seq: Array = []
var total := 0
var turn := 0
var last := -1
var passed: Array = [false, false]
var phase := "discard"
var note := ""
var coach_step := 0
var reduced_motion := false
var four_colour := false
var teach := false
var best_hand := 0
# True when this count beats the saved best (and scores at least 8); announced once.
var new_best := false
var best_announced := false
var teach_hint := ""
var next_seed := -1
var rng := RandomNumberGenerator.new()
# Counting show: steps are {stage, owner, label, pts, cards, title}.
var count_steps: Array = []
var count_index := 0
var count_dealer := 0
var count_base: Array = [0, 0]
var show_count := false
# Computer cards played but shown face down until the reveal delay ends.
var held: Array = []
# Table record (saved). A match counts once, when it ends in play.
var matches_played := 0
var matches_won := 0
var match_recorded := false
# Hand saved last session; restored in _ready only if it checks out.
var pending_round: Variant = null

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var page: VBoxContainer
var scroll: ScrollContainer
var table: Control
var board: PegBoard
var fx_layer: Control
var sheet_layer: Control
var count_timer: Timer
var faces: Dictionary = {}
var look: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var f_rank: Font
var name_you: Label
var name_cpu: Label
var num_you: Label
var num_cpu: Label
var score_you_box: PanelContainer
var score_cpu_box: PanelContainer
var disc: Panel
var disc_top: Label
var disc_num: Label
var starter_tag: Label
var crib_tag: Label
var narr: Label
var coach_ok: Button
var key_btn: Button
var layout
var sheets


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	layout = TableLayout.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var restored := _restore_round(pending_round)
	pending_round = null
	if not restored:
		deal()
	elif phase == "peg":
		advance()
		persist()
	_layout()
	if restored:
		motion.stagger_in(_hand_faces())


func _fonts() -> void:
	f_title = Look.font("res://fonts/Lora-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Lora-Variable.ttf", 700)
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	f_rank = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	look = {
		"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": ON_TABLE, "edge": Color(0, 0, 0, 0.3), "select": GOLD,
		"font": f_rank, "radius": 9, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var v: Variant = s.get("scores")
	var d: Variant = s.get("dealer")
	if v is Array and v.size() == 2 and _is_num(d) and int(d) in [0, 1]:
		if _is_num(v[0]) and _is_num(v[1]) and v[0] >= 0 and v[1] >= 0 and v[0] <= GOAL and v[1] <= GOAL:
			scores = [int(v[0]), int(v[1])]
			dealer = int(d)
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	teach = s.get("teach", false) == true
	var b: Variant = s.get("best_hand", 0)
	best_hand = clampi(int(b), 0, 29) if _is_num(b) else 0
	var mp: Variant = s.get("matches_played", 0)
	matches_played = clampi(int(mp), 0, 100000) if _is_num(mp) else 0
	var mw: Variant = s.get("matches_won", 0)
	matches_won = clampi(int(mw), 0, matches_played) if _is_num(mw) else 0
	pending_round = s.get("round")


func _is_num(v: Variant) -> bool:
	return v is int or v is float


## Snapshot of the hand in progress, or {} outside discard and peg.
func round_snapshot() -> Dictionary:
	if phase != "discard" and phase != "peg":
		return {}
	return {
		"hands": hands.duplicate(true), "kept": kept.duplicate(true), "crib": crib.duplicate(true),
		"starter": starter, "stock": stock.duplicate(true), "seq": seq.duplicate(true),
		"total": total, "turn": turn, "last": last, "passed": passed.duplicate(true),
		"phase": phase, "dealer": dealer,
	}


## Puts back a hand saved by round_snapshot(). Any doubt returns false and the caller deals fresh.
func _restore_round(r: Variant) -> bool:
	if not (r is Dictionary) or winner() >= 0:
		return false
	var ph: Variant = r.get("phase")
	if ph != "discard" and ph != "peg":
		return false
	var dl: Variant = _int_in(r.get("dealer"), 0, 1)
	var hv: Variant = r.get("hands")
	var kv: Variant = r.get("kept")
	var pv: Variant = r.get("passed")
	if dl == null or int(dl) != dealer or not (hv is Array) or hv.size() != 2 or not (kv is Array) or kv.size() != 2:
		return false
	if not (pv is Array) or pv.size() != 2 or not (pv[0] is bool) or not (pv[1] is bool):
		return false
	var h0: Variant = _card_list(hv[0])
	var h1: Variant = _card_list(hv[1])
	var k0: Variant = _card_list(kv[0])
	var k1: Variant = _card_list(kv[1])
	var cr: Variant = _card_list(r.get("crib"))
	var st: Variant = _card_list(r.get("stock"))
	var sq: Variant = _card_list(r.get("seq"))
	var sv: Variant = _int_in(r.get("starter"), -1, 51)
	var tv: Variant = _int_in(r.get("total"), 0, 31)
	var tn: Variant = _int_in(r.get("turn"), 0, 1)
	var la: Variant = _int_in(r.get("last"), -1, 1)
	if null in [h0, h1, k0, k1, cr, st, sq, sv, tv, tn, la]:
		return false
	var hand: Array = [h0, h1]
	var kept_new: Array = [k0, k1]
	var starter_new := int(sv)
	var total_new := int(tv)
	if ph == "discard":
		if starter_new != -1 or h0.size() != 6 or h1.size() != 6 or not cr.is_empty() or not sq.is_empty():
			return false
		if total_new != 0 or not k0.is_empty() or not k1.is_empty() or not _all_distinct([h0, h1, st], 52):
			return false
	else:
		if starter_new < 0 or cr.size() != 4 or k0.size() != 4 or k1.size() != 4:
			return false
		for p in 2:
			for c in hand[p]:
				if not c in kept_new[p]:
					return false
		var run := 0
		for c in sq:
			if not (c in k0 or c in k1) or c in h0 or c in h1:
				return false
			run += R.value(c)
		if run != total_new or not _all_distinct([sq], sq.size()):
			return false
		if not _all_distinct([k0, k1, cr, st, [starter_new]], 52):
			return false
	hands = hand
	kept = kept_new
	crib = cr
	stock = st
	seq = sq
	starter = starter_new
	total = total_new
	turn = int(tn)
	last = int(la)
	passed = [bool(pv[0]), bool(pv[1])]
	phase = str(ph)
	selected = []
	held = []
	show_count = false
	count_steps = []
	count_index = 0
	teach_hint = _practice_hint() if phase == "discard" else ""
	note = "Welcome back. Your hand is as you left it."
	_sync_board(true)
	return true


## Cards as an Array of ints in 0..51, or null if the list holds anything else.
func _card_list(v: Variant) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = _int_in(x, 0, 51)
		if n == null:
			return null
		out.append(n)
	return out


## An int within lo..hi (whole floats accepted), or null.
func _int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not _is_num(v):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


## True when the groups hold exactly `want` cards and no card repeats.
func _all_distinct(groups: Array, want: int) -> bool:
	var seen := {}
	var n := 0
	for g in groups:
		for c in g:
			seen[c] = true
			n += 1
	return n == want and seen.size() == want


func _practice_hint() -> String:
	if not teach:
		return ""
	var pick_two: Array = R.cpu_discards(hands[0])
	return " Practice: on this hand the computer would discard %s and %s." % [R.name_card(pick_two[0]), R.name_card(pick_two[1])]


## Practice hint while pegging: the advised card and why. Empty unless the switch is on.
func peg_hint() -> String:
	if not teach or phase != "peg" or turn != 0 or coach_step < COACH.size():
		return ""
	var advice: Dictionary = Advice.peg_advice(hands[0], seq, total)
	var card: int = advice["card"]
	if card < 0:
		return ""
	return " Practice: %s %s." % [Advice.card_words(card), advice["reason"]]


## Counts the match once, however often the end is reached.
func _record_match() -> void:
	if match_recorded:
		return
	match_recorded = true
	matches_played = mini(matches_played + 1, 100000)
	if winner() == 0:
		matches_won = mini(matches_won + 1, matches_played)


func record_line() -> String:
	if matches_played == 0:
		return ""
	return "Your table: %d match%s · %d won · best hand %d" % [matches_played, "" if matches_played == 1 else "es", matches_won, best_hand]


func persist() -> void:
	save_data({"scores": scores, "dealer": dealer, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "teach": teach, "best_hand": best_hand,
		"round": round_snapshot(), "matches_played": matches_played, "matches_won": matches_won})


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── build (once) ────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = TABLE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color("#1A120C"), 0.07, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_scores()
	board = PegBoard.new()
	board.owner_node = self
	board.accessibility_name = "Peg board"
	page.add_child(board)
	_build_table()
	_build_narr()
	_build_key()
	fx_layer = _layer()
	sheet_layer = _layer()
	count_timer = Timer.new()
	count_timer.one_shot = true
	count_timer.wait_time = COUNT_STEP_S
	count_timer.timeout.connect(_on_count_tick)
	add_child(count_timer)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(titles)
	var title := Look.label(titles, "Cribbage Table", f_title, 28, ON_TABLE)
	title.accessibility_name = "Cribbage Table"
	Look.label(titles, "Race to 121 · two players", f_ui, 16, ON_TABLE.darkened(0.12))
	var menu := Button.new()
	menu.text = "Menu"
	menu.custom_minimum_size = Vector2(88, 48)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.accessibility_name = "Open menu"
	Look.dress(menu, {"normal": Look.box(Color(0, 0, 0, 0), 12, ON_TABLE.darkened(0.3), 2),
		"hover": Look.box(ON_TABLE.darkened(0.15), 12, ON_TABLE, 2),
		"pressed": Look.box(GOLD, 12, GOLD_EDGE, 2), "focus": Look.focus_ring(GOLD, 12),
		"ink": ON_TABLE, "ink_disabled": ON_TABLE}, f_ui_bold, 18)
	menu.pressed.connect(func() -> void:
		motion.press(menu)
		sheets.open_menu())
	row.add_child(menu)


func _score_box(name_text: String, col: Color) -> Array:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", Look.box(CREAM, 12, MAPLE_DEEP, 1, SHADOW, 6, Vector2(0, 3), Vector4(12, 6, 12, 6)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	box.add_child(v)
	var name_l := Look.label(v, name_text, f_ui_bold, 16, col)
	var num_l := Look.label(v, "0", f_num, 34, col)
	num_l.accessibility_name = "%s score" % name_text
	return [box, name_l, num_l]


func _build_scores() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	var you := _score_box("You", COBALT)
	var cpu := _score_box("Computer", CRANBERRY)
	score_you_box = you[0]
	name_you = you[1]
	num_you = you[2]
	score_cpu_box = cpu[0]
	name_cpu = cpu[1]
	num_cpu = cpu[2]
	row.add_child(score_you_box)
	row.add_child(score_cpu_box)


func _build_narr() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	narr = Look.label(row, "", f_ui, 16, ON_TABLE)
	narr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narr.custom_minimum_size.y = 46
	narr.accessibility_name = "Narration"
	coach_ok = Button.new()
	coach_ok.text = "Got it"
	coach_ok.custom_minimum_size = Vector2(80, 46)
	coach_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_ok.visible = false
	Look.dress(coach_ok, {"normal": Look.key(GOLD, 12, GOLD_EDGE, 3), "hover": Look.key(GOLD.lightened(0.1), 12, GOLD_EDGE, 3),
		"pressed": Look.box(GOLD_EDGE, 12, GOLD_EDGE, 1), "focus": Look.focus_ring(INK, 12), "ink": INK}, f_ui_bold, 16)
	coach_ok.pressed.connect(func() -> void:
		motion.press(coach_ok)
		_advance_coach())
	row.add_child(coach_ok)


func _build_table() -> void:
	table = Control.new()
	table.custom_minimum_size = Vector2(0, TableLayout.TABLE_H)
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.clip_contents = false
	page.add_child(table)
	# The disc is a fixed-size panel with two free-positioned labels (no container sizing).
	disc = Panel.new()
	disc.size = Vector2(176, 96)
	disc.add_theme_stylebox_override("panel", Look.box(MAPLE, 48, MAPLE_DEEP, 2, SHADOW, 6, Vector2(0, 3), Vector4(0, 0, 0, 0)))
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(disc)
	disc_top = Look.label(disc, "", f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	disc_top.position = Vector2(0, 12)
	disc_top.size = Vector2(176, 22)
	disc_num = Look.label(disc, "", f_num, 42, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	disc_num.position = Vector2(0, 30)
	disc_num.size = Vector2(176, 58)
	disc_num.accessibility_name = "Running count"
	starter_tag = Look.label(table, "Starter", f_ui_bold, 16, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, false)
	starter_tag.position = Vector2(0, TableLayout.PILE_Y - 24)
	starter_tag.size = Vector2(90, 22)
	crib_tag = Look.label(table, "Crib", f_ui_bold, 16, ON_TABLE, HORIZONTAL_ALIGNMENT_RIGHT, false)
	crib_tag.size = Vector2(120, 22)
	table.resized.connect(layout.snap_place)


func _build_key() -> void:
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 58)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(GOLD, 14, GOLD_EDGE, 4), "hover": Look.key(GOLD.lightened(0.08), 14, GOLD_EDGE, 4),
		"pressed": Look.box(GOLD_EDGE, 14, GOLD_EDGE, 1), "disabled": Look.box(MAPLE_DEEP, 14, MAPLE_DEEP, 1),
		"focus": Look.focus_ring(ON_TABLE, 14), "ink": INK, "ink_disabled": INK.lightened(0.2)}, f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	page.add_child(key_btn)


func _layout() -> void:
	render()


# ── flow: deal, discard, peg, count ─────────────────────────────────────────
func winner() -> int:
	for p in 2:
		if scores[p] >= GOAL:
			return p
	return -1


func who(p: int) -> String:
	return "You" if p == 0 else "Computer"


func _stop_count() -> void:
	count_timer.stop()


func deal() -> void:
	_stop_count()
	show_count = false
	count_steps = []
	count_index = 0
	new_best = false
	best_announced = false
	if winner() >= 0:
		phase = "finished"
		note = "Match over. %s won %d–%d." % [who(winner()), scores[0], scores[1]]
		render()
		return
	var fresh := R.deck()
	if next_seed >= 0:
		rng.seed = next_seed
		for i in range(fresh.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: int = fresh[i]
			fresh[i] = fresh[j]
			fresh[j] = tmp
		next_seed = -1
	else:
		fresh.shuffle()
	stock = fresh
	hands = [[], []]
	kept = [[], []]
	crib.clear()
	selected.clear()
	seq.clear()
	held.clear()
	total = 0
	starter = -1
	last = -1
	passed = [false, false]
	phase = "discard"
	for i in 6:
		hands[0].append(stock.pop_back())
		hands[1].append(stock.pop_back())
	turn = 1 - dealer
	teach_hint = _practice_hint()
	note = "Choose two cards for %s crib." % ("your" if dealer == 0 else "the computer's")
	_sync_board(true)
	# Save the fresh hand at once, so relaunching resumes it instead of redealing.
	persist()
	render()
	motion.stagger_in(_hand_faces())


func _hand_faces() -> Array:
	var out: Array = []
	for c in hands[0]:
		out.append(_face(c))
	return out


func restart() -> void:
	scores = [0, 0]
	dealer = 0
	match_recorded = false
	deal()
	persist()


func pick(c: int) -> void:
	if phase == "discard":
		if c in selected:
			selected.erase(c)
		elif selected.size() < 2:
			selected.append(c)
		else:
			note = "Two cards are chosen. Tap one of them again to unchoose it."
		Feedback.play("tap", self)
		render()
	elif phase == "peg":
		if turn != 0 or not c in hands[0]:
			return
		if not c in R.legal(hands[0], total):
			motion.shake(_face(c), 6.0)
			Feedback.play("error", self)
			note = "%s would take the count to %d. Choose a card that keeps it at 31 or under." % [R.name_card(c), total + R.value(c)]
			render()
			return
		selected = [] if selected == [c] else [c]
		Feedback.play("tap", self)
		render()


func _on_card(c: int) -> void:
	pick(c)


func discard() -> void:
	if phase != "discard" or selected.size() != 2:
		return
	for c in selected:
		hands[0].erase(c)
		crib.append(c)
	selected.clear()
	for c in R.cpu_discards(hands[1]):
		hands[1].erase(c)
		crib.append(c)
	kept = hands.duplicate(true)
	starter = stock.pop_back()
	phase = "peg"
	note = "Starter %s. %s leads." % [R.name_card(starter), "You" if dealer == 1 else "Computer"]
	if R.rank(starter) == 11:
		award(dealer, 2)
		note += " His heels: %s +2." % who(dealer)
		if _check_finish():
			persist()
			render()
			return
	if coach_step == 0:
		coach_step = 1
	persist()
	advance()
	render()
	Feedback.play("place", self)


func award(p: int, n: int) -> void:
	if n <= 0:
		return
	scores[p] = mini(GOAL, scores[p] + n)


## Ends the match if someone reached 121 during pegging.
func _check_finish() -> bool:
	if winner() >= 0 and phase == "peg":
		phase = "finished"
		note += " %s reached %d." % [who(winner()), GOAL]
		_record_match()
		return true
	return false


func reset_count() -> void:
	var lead := 1 - last if last >= 0 else turn
	seq.clear()
	total = 0
	passed = [false, false]
	last = -1
	turn = lead if not hands[lead].is_empty() else 1 - lead


func play_card(p: int, c: int) -> void:
	if phase != "peg" or p != turn or not c in R.legal(hands[p], total):
		return
	var pts := R.peg_points(seq, c, total)
	hands[p].erase(c)
	total += R.value(c)
	seq.append(c)
	if p == 1 and not reduced_motion and is_inside_tree():
		held.append(c)
		get_tree().create_timer(CPU_REVEAL_S).timeout.connect(_reveal.bind(c))
	last = p
	selected.clear()
	note = "%s played %s. Count %d." % ["You" if p == 0 else "Computer", R.name_card(c), total]
	if pts > 0:
		note += " +%d." % pts
		board.flash_chip(p, "+%d" % pts)
	award(p, pts)
	if _check_finish():
		persist()
		return
	turn = 1 - p
	if total == 31:
		reset_count()
	elif hands[0].is_empty() and hands[1].is_empty():
		note += " Last card +1."
		award(p, 1)
		if _check_finish():
			persist()
			return
		reset_count()


## Turns a computer card face up once its reveal delay has passed.
func _reveal(c: int) -> void:
	held.erase(c)
	render()


func advance() -> void:
	# Runs only forced passes and computer moves; stops at a player decision.
	for step in range(40):
		if phase != "peg":
			return
		if hands[0].is_empty() and hands[1].is_empty():
			count_round()
			return
		var legal := R.legal(hands[turn], total)
		if passed[turn] or legal.is_empty():
			passed[turn] = true
			if passed[1 - turn]:
				if last >= 0:
					note += " Go: %s +1." % who(last)
					award(last, 1)
					if _check_finish():
						persist()
						return
				reset_count()
			else:
				if turn == 0:
					note += " You have no card that fits, so Go."
				turn = 1 - turn
			continue
		if turn == 0:
			return
		play_card(1, R.cpu_play(hands[1], seq, total))


func human_play(c: int) -> void:
	play_card(0, c)
	if coach_step == 1 and phase != "discard":
		coach_step = 2
	advance()
	persist()
	render()


func count_round() -> void:
	if phase != "peg":
		return
	var first := 1 - dealer
	var a := R.hand_points(kept[first], starter)
	var b := R.hand_points(kept[dealer], starter)
	var d := R.hand_points(crib, starter, true)
	count_base = scores.duplicate()
	count_dealer = dealer
	count_steps = _build_steps(first)
	count_index = 0
	show_count = true
	var mine := int(R.hand_points(kept[0], starter)["total"])
	new_best = mine >= 8 and mine > best_hand
	best_announced = false
	best_hand = maxi(best_hand, mine)
	phase = "counted"
	award(first, a["total"])
	award(dealer, b["total"])
	award(dealer, d["total"])
	dealer = 1 - dealer
	if winner() >= 0:
		# Recorded now so a relaunch mid-show cannot lose the finished match.
		_record_match()
	note = "Counting. Non-dealer hand first."
	persist()
	if reduced_motion:
		count_index = count_steps.size()
		_finish_count()
	else:
		count_timer.start(COUNT_STEP_S)


func _build_steps(first: int) -> Array:
	var out: Array = []
	var specs := [
		[kept[first], first, false, "Non-dealer hand · %s" % who(first)],
		[kept[count_dealer], count_dealer, false, "Dealer's hand · %s" % who(count_dealer)],
		[crib, count_dealer, true, "Crib · %s" % who(count_dealer)],
	]
	for stage in 3:
		var spec: Array = specs[stage]
		for ln in CountLines.lines(spec[0], starter, spec[2]):
			out.append({"stage": stage, "owner": spec[1], "label": ln["label"], "pts": ln["pts"],
				"cards": ln["cards"], "title": spec[3]})
	return out


func _on_count_tick() -> void:
	_reveal_next()


func _on_key() -> void:
	match phase:
		"discard":
			discard()
		"peg":
			if turn == 0 and selected.size() == 1:
				human_play(selected[0])
		"counted":
			if count_index < count_steps.size():
				_reveal_next()
			else:
				deal()
		"finished":
			restart()


func _reveal_next() -> void:
	count_timer.stop()
	if phase != "counted" or count_index >= count_steps.size():
		return
	if coach_step == 2:
		_advance_coach()
	var st: Dictionary = count_steps[count_index]
	count_index += 1
	var pts := int(st["pts"])
	note = "%s: %s." % [st["title"], st["label"]] if pts == 0 else "%s · +%d." % [st["label"], pts]
	# Your hand's last line gets the new-best note; a final line defers to _finish_count.
	if count_index < count_steps.size() and _is_last_line_of_my_hand(count_index - 1):
		var said := _announce_best()
		note += said
		if said != "" and not reduced_motion:
			motion.pulse(score_you_box, 0.06)
	if pts > 0:
		board.flash_chip(int(st["owner"]), "+%d" % pts)
		Feedback.play("chime", self)
	else:
		Feedback.play("tap", self)
	if count_index < count_steps.size():
		if not reduced_motion:
			count_timer.start(COUNT_STEP_S)
	else:
		_finish_count()
	render()


func _finish_count() -> void:
	count_timer.stop()
	if winner() >= 0:
		phase = "finished"
		note = "%s won %d–%d." % [who(winner()), scores[0], scores[1]]
		note += _announce_best()
		_record_match()
		persist()
		render()
		var t := get_tree().create_timer(0.0 if motion.reduced_motion else 0.75)
		t.timeout.connect(sheets.show_win)
	else:
		note = "Count complete. %s deals next." % ("You" if dealer == 0 else "Computer")
		note += _announce_best()
		render()


## " New best hand: N." once per count, or "" if there is nothing new to say.
func _announce_best() -> String:
	if not new_best or best_announced:
		return ""
	best_announced = true
	return " New best hand: %d." % best_hand


## True when step k is the last line of the player's hand (stage 0 or 1).
func _is_last_line_of_my_hand(k: int) -> bool:
	var st: Dictionary = count_steps[k]
	if int(st["owner"]) != 0 or int(st["stage"]) >= 2:
		return false
	return k == count_steps.size() - 1 or int(count_steps[k + 1]["stage"]) != int(st["stage"])


func _advance_coach() -> void:
	if coach_step >= COACH.size():
		return
	coach_step += 1
	persist()
	render()
	motion.pulse(narr, 0.03)


func _sync_board(instant: bool = false) -> void:
	for p in 2:
		board.set_goal(p, _peg_value(p), instant)


## Visible peg position: the true score, except while the show is revealing a hand.
func _peg_value(p: int) -> int:
	if not show_count:
		return scores[p]
	var v: int = count_base[p]
	for k in count_index:
		if int(count_steps[k]["owner"]) == p:
			v += int(count_steps[k]["pts"])
	return mini(GOAL, v)


# ── render (updates persistent nodes) ───────────────────────────────────────
func render() -> void:
	if not is_inside_tree() or name_you == null:
		return
	var done := phase == "finished"
	num_you.text = str(scores[0])
	num_cpu.text = str(scores[1])
	name_you.text = "You · deals" if dealer == 0 and not done else "You"
	name_cpu.text = "Computer · deals" if dealer == 1 and not done else "Computer"
	_sync_board()
	_update_disc()
	var coaching := coach_step < COACH.size() and not done
	var hint := teach_hint if phase == "discard" else (peg_hint() if phase == "peg" else "")
	narr.text = COACH[coach_step] if coaching else note + hint
	coach_ok.visible = coaching
	_update_key()
	layout.place_all()


func _update_disc() -> void:
	match phase:
		"discard":
			disc_top.text = "Crib"
			disc_num.text = "%d of 2" % selected.size()
		"peg":
			disc_top.text = "Count"
			disc_num.text = str(total)
		"counted":
			disc_top.text = count_title()
			disc_num.text = str(_stage_points())
		_:
			disc_top.text = "Match"
			disc_num.text = "%d–%d" % [scores[0], scores[1]]


func count_title() -> String:
	if count_steps.is_empty():
		return "Count"
	var stage := 0 if count_index == 0 else int(count_steps[count_index - 1]["stage"])
	return ["Non-dealer", "Dealer", "Crib"][stage]


func _stage_points() -> int:
	if count_steps.is_empty() or count_index == 0:
		return 0
	var stage := int(count_steps[count_index - 1]["stage"])
	var sum := 0
	for k in count_index:
		if int(count_steps[k]["stage"]) == stage:
			sum += int(count_steps[k]["pts"])
	return sum


func _update_key() -> void:
	key_btn.disabled = false
	match phase:
		"discard":
			key_btn.text = "Discard to crib"
			key_btn.disabled = selected.size() != 2
		"peg":
			key_btn.text = "Play card"
			key_btn.disabled = turn != 0 or selected.size() != 1
		"counted":
			key_btn.text = "Next count" if count_index < count_steps.size() else "Next deal"
		"finished":
			key_btn.text = "New game"
		_:
			key_btn.text = "Next deal"
			key_btn.disabled = true
	key_btn.accessibility_name = key_btn.text


func _face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c) - 1], R.SUITS[R.suit(c)], look)
	f.pressed.connect(_on_card.bind(c))
	table.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	scores = [0, 0]
	dealer = 0
	coach_step = COACH.size()
	reduced_motion = false
	next_seed = seed_value
	deal()


func qa_play_moves(n: int) -> void:
	for k in n:
		if phase == "discard" and hands[0].size() >= 2:
			pick(hands[0][0])
			pick(hands[0][1])
			discard()
		elif phase == "peg" and turn == 0:
			var legal := R.legal(hands[0], total)
			if legal.is_empty():
				break
			human_play(legal[0])
		else:
			break


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(7)
			qa_play_moves(3)
		"show":
			qa_reset(11)
			qa_play_moves(1)
			var guard := 0
			while phase == "peg" and guard < 60:
				guard += 1
				var legal := R.legal(hands[0], total) if turn == 0 else []
				if legal.is_empty():
					break
				human_play(legal[0])
			if phase == "counted":
				for k in mini(4, count_steps.size()):
					_reveal_next()
				_stop_count()
			render()
		"win":
			qa_reset(3)
			scores = [GOAL, 97]
			phase = "finished"
			note = "You won 121–97."
			best_hand = 16
			render()
			sheets.show_win()
		"menu":
			qa_reset(7)
			sheets.open_menu()
