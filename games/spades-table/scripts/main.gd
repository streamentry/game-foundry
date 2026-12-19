extends Control
## Spades Table: flow, state and persistence. Rules live in rules.gd, the computer
## players in ai.gd, card positions in table.gd and sheets in sheets.gd.
## Identity: lamp-lit teal felt, ivory cards, copper and brass. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const TableLayout = preload("res://scripts/table.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Hud = preload("res://scripts/hud.gd")
const LastTrick = preload("res://scripts/last_trick.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const I18n = preload("res://scripts/i18n.gd")
const HC = preload("res://scripts/hand_check.gd")
const Language = preload("res://scripts/language.gd")

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const FELT := Color("#1D393E")
const FELT_DEEP := Color("#14292D")
const ON_FELT := Color("#EAF1EC")
const IVORY := Color("#FBF7EE")
const INK := Color("#1E2629")
const US := Color("#1D6A85")
const THEM := Color("#A4502A")
const COPPER := Color("#D9894A")
const COPPER_EDGE := Color("#8E4F22")
const BRASS := Color("#F2C14E")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#2E5560")

const SAVE := "user://spades_v1.json"
const TARGETS := [500, 300]
const AI_BID_S := 0.5
const AI_PLAY_S := 0.55
const TRICK_PAUSE_S := 0.9
const UNDO_DEPTH := 30
const COACH := [
	"Tap a number: the tricks you expect to win.",
	"Follow the suit led. Spades beat other suits.",
	"Your bid plus Partner's is your team's goal.",
]

# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0]
var bags: Array = [0, 0]
var dealer := 3
var hand_no := 1
var hands: Array = [[], [], [], []]
var bids: Array = [-1, -1, -1, -1]
var tricks: Array = [0, 0, 0, 0]
var trick: Array = []
var last_trick: Dictionary = {}  # {cards, seats, winner} of the last trick collected this hand
var leader := 0
var turn := 0
var broken := false
var seen: Array = []
var voids: Array = [[], [], [], []]
var phase := "bid"  # bid, play, trick, hand_end, finished
var result: Dictionary = {}
var target := 500
var selected := -1
var bid_pick := -1
var hint_card := -1
var why_text := ""
var note := ""
var coach_step := 0
var reduced_motion := false
var lang := ""  # the player's language ("" follows the device); an optional save key
var four_colour := false
var undo_stack: Array = []
var instant := false  # tests: computer steps run at once
var next_seed := -1
var rng := RandomNumberGenerator.new()
# Records (saved).
var games_played := 0
var games_won := 0
var best_hand := 0
var nils_made := 0
var game_recorded := false
var pending_hand: Variant = null

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var page: VBoxContainer
var scroll: ScrollContainer
var margin: MarginContainer
var table: Control
var fx_layer: Control
var sheet_layer: Control
var step_timer: Timer
var faces: Dictionary = {}
var look: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var layout
var sheets
var hud


func _ready() -> void:
	motion.owner = self
	_load()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	layout = TableLayout.new(self)
	sheets = Sheets.new(self)
	hud = Hud.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var restored := _restore_hand(pending_hand)
	pending_hand = null
	if not restored:
		deal()
	else:
		_pump()
	_layout()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/Alegreya-Variable.ttf", 800, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		TranslationServer.set_locale("en")
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#CFE3DD"), "edge": Color(0, 0, 0, 0.3), "select": BRASS,
		"font": f_num, "radius": 8, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var sc: Variant = s.get("scores")
	var bg: Variant = s.get("bags")
	if sc is Array and sc.size() == 2 and bg is Array and bg.size() == 2:
		var ok := true
		for v in sc:
			ok = ok and HC.int_in(v, -5000, 5000) != null
		for v in bg:
			ok = ok and HC.int_in(v, 0, 9) != null
		if ok:
			scores = [int(sc[0]), int(sc[1])]
			bags = [int(bg[0]), int(bg[1])]
	var d: Variant = HC.int_in(s.get("dealer"), 0, 3)
	dealer = int(d) if d != null else 3
	var hn: Variant = HC.int_in(s.get("hand_no"), 1, 999)
	hand_no = int(hn) if hn != null else 1
	var tg: Variant = s.get("target", 500)
	target = int(tg) if HC.is_num(tg) and int(tg) in TARGETS else 500
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if HC.is_num(c) else COACH.size()
	reduced_motion = HC.flag(s.get("reduced_motion", false))
	four_colour = HC.flag(s.get("four_colour", false))
	var lg: Variant = s.get("lang", "")
	lang = str(lg) if I18n.is_known(str(lg)) else ""
	look["four_color"] = four_colour
	var gp: Variant = HC.int_in(s.get("games_played", 0), 0, 100000)
	games_played = int(gp) if gp != null else 0
	var gw: Variant = HC.int_in(s.get("games_won", 0), 0, games_played)
	games_won = int(gw) if gw != null else 0
	var bh: Variant = HC.int_in(s.get("best_hand", 0), 0, 1000)
	best_hand = int(bh) if bh != null else 0
	var nm: Variant = HC.int_in(s.get("nils_made", 0), 0, 100000)
	nils_made = int(nm) if nm != null else 0
	game_recorded = HC.flag(s.get("game_recorded", false))
	pending_hand = s.get("hand")


func hand_snapshot() -> Dictionary:
	if phase != "bid" and phase != "play" and phase != "trick":
		return {}
	return {"hands": hands.duplicate(true), "bids": bids.duplicate(), "tricks": tricks.duplicate(),
		"trick": trick.duplicate(), "last_trick": last_trick.duplicate(true), "leader": leader, "turn": turn, "broken": broken,
		"seen": seen.duplicate(), "voids": voids.duplicate(true), "phase": phase}


## Puts back a hand saved by hand_snapshot(). Any doubt returns false and a fresh hand is dealt.
func _restore_hand(h: Variant) -> bool:
	if not (h is Dictionary) or R.winner(scores, target) >= 0:
		return false
	var ph: Variant = h.get("phase")
	if not ph in ["bid", "play", "trick"]:
		return false
	var hv: Variant = h.get("hands")
	if not (hv is Array) or hv.size() != 4:
		return false
	var new_hands: Array = []
	for x in hv:
		var cl: Variant = HC.card_list(x)
		if cl == null or cl.size() > 13:
			return false
		new_hands.append(cl)
	var tr: Variant = HC.card_list(h.get("trick"))
	var sn: Variant = HC.card_list(h.get("seen"))
	var bv: Variant = h.get("bids")
	var tv: Variant = h.get("tricks")
	var vv: Variant = h.get("voids")
	var ld: Variant = HC.int_in(h.get("leader"), 0, 3)
	var tn: Variant = HC.int_in(h.get("turn"), 0, 3)
	if null in [tr, sn, ld, tn] or not (bv is Array) or bv.size() != 4 or not (tv is Array) or tv.size() != 4:
		return false
	if not (vv is Array) or vv.size() != 4 or tr.size() > 4:
		return false
	var new_bids: Array = []
	var new_tricks: Array = []
	var taken := 0
	for i in 4:
		var b: Variant = HC.int_in(bv[i], -1, 13)
		var t: Variant = HC.int_in(tv[i], 0, 13)
		if b == null or t == null:
			return false
		new_bids.append(b)
		new_tricks.append(t)
		taken += int(t)
	# Every card is either in a hand or already seen; nothing repeats.
	var all: Dictionary = {}
	for cl in new_hands:
		for c in cl:
			all[c] = true
	for c in sn:
		all[c] = true
	if all.size() != 52 or taken * 4 + tr.size() != sn.size():
		return false
	if not HC.fits_phase(str(ph), int(ld), int(tn), new_bids, new_hands, tr, sn):
		return false
	var new_voids: Array = []
	for x in vv:
		var vs: Variant = HC.card_list(x)
		if vs == null or vs.any(func(v: int) -> bool: return v > 3):
			return false
		new_voids.append(vs)
	hands = new_hands
	bids = new_bids
	tricks = new_tricks
	trick = tr
	seen = sn
	voids = new_voids
	last_trick = LastTrick.valid(h.get("last_trick"))
	leader = int(ld)
	turn = int(tn)
	broken = HC.flag(h.get("broken", false))
	phase = str(ph)
	selected = -1
	bid_pick = -1
	hint_card = -1
	note = I18n.t("Welcome back. Your hand is as you left it.")
	return true


func persist() -> void:
	save_data({"scores": scores, "bags": bags, "dealer": dealer, "hand_no": hand_no, "target": target,
		"coach": coach_step, "reduced_motion": reduced_motion, "four_colour": four_colour,
		"games_played": games_played, "games_won": games_won, "best_hand": best_hand,
		"nils_made": nils_made, "game_recorded": game_recorded, "hand": hand_snapshot(), "lang": lang})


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


# ── build ───────────────────────────────────────────────────────────────────
func _build() -> void:
	layout_direction = I18n.direction()
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	hud.build_header(page)
	hud.build_scores(page)
	table = Control.new()
	table.custom_minimum_size = Vector2(0, layout.table_min())
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the seats keep their places in every language
	page.add_child(table)
	hud.build_table(table)
	table.resized.connect(layout.snap_place)
	hud.build_status(page)
	var hand_area := Control.new()
	hand_area.custom_minimum_size = Vector2(0, layout.hand_area_h())
	hand_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(hand_area)
	layout.hand_area = hand_area
	hand_area.resized.connect(layout.snap_place)
	hud.build_actions(page)
	scroll.resized.connect(_fit_page)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.z_index = 100
	step_timer = Timer.new()
	step_timer.one_shot = true
	step_timer.timeout.connect(_on_step)
	add_child(step_timer)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	var was: bool = layout.compact
	layout.compact = get_viewport_rect().size.y < TableLayout.COMPACT_BELOW_H
	if was != layout.compact or table.custom_minimum_size.y != layout.table_min():
		table.custom_minimum_size.y = layout.table_min()
		layout.hand_area.custom_minimum_size.y = layout.hand_area_h()
	_fit_page()
	render()


## The page fills the visible height, so the table grows into spare room and the
## hand and buttons sit at the bottom of the screen.
func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


# ── flow ────────────────────────────────────────────────────────────────────
func seat_name(s: int) -> String:
	return I18n.t(["You", "West", "Partner", "East"][s])


func deal() -> void:
	if step_timer != null:
		step_timer.stop()
	if R.winner(scores, target) >= 0:
		phase = "finished"
		render()
		return
	var d := R.deck()
	if next_seed >= 0:
		rng.seed = next_seed
		next_seed = -1
	else:
		rng.randomize()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	dealer = R.next_seat(dealer)
	hands = [[], [], [], []]
	for i in 52:
		hands[(dealer + 1 + i) % 4].append(d[i])
	hands[0] = R.sorted_hand(hands[0])
	bids = [-1, -1, -1, -1]
	tricks = [0, 0, 0, 0]
	trick = []
	last_trick = {}
	seen = []
	voids = [[], [], [], []]
	broken = false
	leader = R.next_seat(dealer)
	turn = leader
	phase = "bid"
	result = {}
	selected = -1
	bid_pick = -1
	hint_card = -1
	why_text = ""
	undo_stack = []
	note = ""
	hud.clear_stamps()
	persist()
	render()
	motion.stagger_in(_hand_faces())
	_pump()


func _hand_faces() -> Array:
	var out: Array = []
	for c in hands[0]:
		out.append(face(c))
	return out


func new_game() -> void:
	scores = [0, 0]
	bags = [0, 0]
	hand_no = 1
	dealer = 3
	game_recorded = false
	deal()


## The bid order runs from the seat after the dealer; `turn` is the next bidder.
func bids_done() -> bool:
	return not -1 in bids


func pick_bid(n: int) -> void:
	if phase != "bid" or turn != 0 or n < 0 or n > 13:
		return
	bid_pick = n
	Feedback.play("tap", self)
	render()


func confirm_bid() -> void:
	if phase != "bid" or turn != 0 or bid_pick < 0:
		return
	_push_undo()
	bids[0] = bid_pick
	note = I18n.t("You bid %s.") % (I18n.t("Nil") if bid_pick == 0 else str(bid_pick))
	bid_pick = -1
	hint_card = -1
	if coach_step == 0:
		coach_step = 1
	_after_bid(0)
	Feedback.play("place", self)


func _after_bid(seat: int) -> void:
	turn = R.next_seat(seat)
	if bids_done():
		phase = "play"
		turn = leader
	persist()
	render()
	_pump()


func tap_card(c: int) -> void:
	if phase != "play" or turn != 0 or not c in hands[0]:
		return
	var why := R.illegal_reason(hands[0], trick, broken, c)
	if why != "":
		motion.shake(face(c), 6.0)
		Feedback.play("error", self)
		note = why
		render()
		return
	if selected == c:
		play_human(c)
		return
	selected = c
	Feedback.play("tap", self)
	render()


func play_selected() -> void:
	if selected >= 0:
		play_human(selected)


func play_human(c: int) -> void:
	if phase != "play" or turn != 0 or not c in R.legal(hands[0], trick, broken):
		return
	_push_undo()
	hint_card = -1
	_play(0, c)
	if coach_step == 1:
		coach_step = 2
	persist()
	render()
	_pump()


func _play(seat: int, c: int) -> void:
	if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
		voids[seat].append(R.suit(trick[0]))
	if R.suit(c) == R.SPADE and not broken:
		broken = true
		if not trick.is_empty():
			note = I18n.t("Spades are broken.")
	hands[seat].erase(c)
	trick.append(c)
	seen.append(c)
	selected = -1
	Feedback.play("place", self)
	if trick.size() == 4:
		phase = "trick"
		var w := R.seat_of(leader, R.winning_index(trick))
		note = I18n.t("%s won the trick.") % seat_name(w)
	else:
		turn = R.next_seat(seat)
		if turn == 0:
			note = I18n.t("Your turn.")


## Clears a finished trick to its winner and moves on.
func collect() -> void:
	if phase != "trick":
		return
	var w := R.seat_of(leader, R.winning_index(trick))
	tricks[w] += 1
	last_trick = LastTrick.make(trick, leader, w)
	layout.collect(trick.duplicate(), w)
	trick = []
	leader = w
	turn = w
	if coach_step == 2:
		coach_step = 3
	if hands[0].is_empty():
		_end_hand()
		return
	phase = "play"
	note = I18n.t("Your lead.") if w == 0 else I18n.t("%s leads.") % seat_name(w)
	persist()
	render()


## True when a trick was collected this hand, so the last-trick peek has something to show.
func can_peek() -> bool:
	return not last_trick.is_empty()


func _end_hand() -> void:
	result = R.score_hand(bids, tricks, bags)
	var before := scores.duplicate()
	for t in 2:
		scores[t] = clampi(int(scores[t]) + int(result["delta"][t]), -5000, 5000)
	bags = result["bags"]
	result["before"] = before
	result["bids"] = bids.duplicate()
	result["tricks"] = tricks.duplicate()
	best_hand = maxi(best_hand, int(result["delta"][0]))
	if bids[0] == 0 and tricks[0] == 0:
		nils_made += 1
	phase = "hand_end"
	undo_stack = []
	hand_no += 1
	if R.winner(scores, target) >= 0:
		_record_game()
	persist()
	render()
	hud.stamp_hand(result)
	sheets.show_hand(result)


func _record_game() -> void:
	if game_recorded:
		return
	game_recorded = true
	games_played = mini(games_played + 1, 100000)
	if R.winner(scores, target) == 0:
		games_won = mini(games_won + 1, games_played)


func next_hand() -> void:
	sheets.close_sheets()
	if R.winner(scores, target) >= 0:
		phase = "finished"
		persist()
		render()
		sheets.show_win()
		return
	deal()


# ── computer steps ──────────────────────────────────────────────────────────
## Runs computer turns: at once in tests, one per timer tick in play.
func _pump() -> void:
	if instant:
		var guard := 0
		while _auto_delay() >= 0.0 and guard < 400:
			guard += 1
			_auto_step()
		render()
		return
	if step_timer == null or not step_timer.is_stopped():
		return
	var d := _auto_delay()
	if d >= 0.0:
		step_timer.start(maxf(d, 0.05))


func _on_step() -> void:
	_auto_step()
	render()
	_pump()


## Seconds before the next computer step, or -1 when the player must act.
func _auto_delay() -> float:
	match phase:
		"bid":
			return AI_BID_S if turn != 0 else -1.0
		"play":
			return AI_PLAY_S if turn != 0 else -1.0
		"trick":
			return TRICK_PAUSE_S
	return -1.0


func _auto_step() -> void:
	match phase:
		"bid":
			if turn != 0:
				bids[turn] = AI.choose_bid(hands[turn], bids[R.partner(turn)])
				_after_bid(turn)
		"play":
			if turn != 0:
				_play(turn, AI.choose(context(turn))["card"])
				persist()
		"trick":
			collect()


func context(seat: int) -> Dictionary:
	return {"hand": hands[seat], "seat": seat, "trick": trick, "leader": leader, "bids": bids,
		"tricks": tricks, "broken": broken, "seen": seen, "voids": voids}


# ── hint and undo ───────────────────────────────────────────────────────────
func hint() -> void:
	if phase == "bid" and turn == 0:
		var h: Dictionary = AI.bid_hint(hands[0], bids[2])
		bid_pick = h["bid"]
		why_text = I18n.t("Bid %s. %s") % [I18n.t("Nil") if h["bid"] == 0 else str(h["bid"]), h["reason"]]
		note = I18n.t("Hint: bid %s.") % (I18n.t("Nil") if h["bid"] == 0 else str(h["bid"]))
	elif phase == "play" and turn == 0:
		var p: Dictionary = AI.choose(context(0))
		hint_card = p["card"]
		selected = hint_card
		why_text = I18n.t("%s: %s") % [R.name_card(hint_card), p["reason"]]
		note = I18n.t("Hint: %s.") % R.name_card(hint_card)
	else:
		return
	Feedback.play("chime", self)
	render()


func _push_undo() -> void:
	undo_stack.append(hand_snapshot())
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and (phase == "bid" or phase == "play" or phase == "trick")


func undo() -> void:
	if not can_undo():
		return
	step_timer.stop()
	var snap: Dictionary = undo_stack.pop_back()
	_restore_hand(snap)
	note = I18n.t("Undone.")
	persist()
	Feedback.play("page", self)
	render()
	_pump()


# ── language ────────────────────────────────────────────────────────────────
## Switches the game's language ("" follows the device), saves it and rebuilds the screen.
func set_language(code: String) -> void:
	Language.switch(self, code)


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if phase == "finished":
		var w := R.winner(scores, target)
		return I18n.t("%s won %d–%d.") % [I18n.t("Your team") if w == 0 else I18n.t("Them"), scores[w], scores[1 - w]]
	if coach_step < COACH.size():
		var step_phase: String = ["bid", "play", "play"][coach_step]
		if phase == step_phase and (coach_step != 1 or turn == 0):
			return I18n.t(COACH[coach_step])
	if phase == "bid":
		return I18n.t("Your bid.") if turn == 0 else I18n.t("%s is bidding.") % seat_name(turn)
	if phase == "hand_end":
		return I18n.t("Hand over.")
	return note if note != "" else (I18n.t("Your turn.") if turn == 0 else I18n.t("%s to play.") % seat_name(turn))


func render() -> void:
	if not is_inside_tree() or hud == null or not hud.built:
		return
	hud.render()
	layout.place_all()


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.accessibility_name = R.words(c)  # the kit's English name, in this language
	f.tooltip_text = f.accessibility_name
	f.pressed.connect(tap_card.bind(c))
	table.add_child(f)
	faces[c] = f
	return f


func qa_reset(seed_value: int) -> void:
	QaHooks.reset(self, seed_value)


func qa_mode(mode: String) -> void:
	if "@" in mode:  # "mid@ka": switch language first, for translated captures
		set_language(mode.get_slice("@", 1))
		mode = mode.get_slice("@", 0)
	QaHooks.mode(self, mode)
