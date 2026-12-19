extends Control
## Euchre Table: flow, state and persistence. Rules live in rules.gd, the computer
## players in ai.gd, card positions in table.gd and sheets in sheets.gd.
## Identity: lakehouse night, navy felt, ivory cards, amber and pine. See ../DESIGN.md.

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

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const FELT := Color("#1E2B45")
const FELT_DEEP := Color("#141D31")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const AMBER := Color("#E8A93C")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#2D4370")

const SAVE := "user://euchre_v1.json"
const TARGETS := [10, 5]
const AI_CALL_S := 0.6
const AI_PLAY_S := 0.55
const TRICK_PAUSE_S := 0.9
const UNDO_DEPTH := 30
const LEDGER_MAX := 40
const LEDGER_RANGE := [0, 4]  # points one side can score in a hand
const COACH := [
	"Order up makes this card's suit trump. Or pass.",
	"Follow suit. Trump beats every other suit.",
	"Your side needs 3 of the 5 tricks.",
]
const PHASES := ["call1", "call2", "discard", "play", "trick"]

# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0]
var dealer := 3
var hand_no := 1
var hands: Array = [[], [], [], []]
var kitty: Array = []  # cards in no hand and not played
var up := -1  # the turned card
var trump := -1
var maker := -1
var alone_seat := -1
var go_alone := false  # your Alone switch while calling
var tricks: Array = [0, 0, 0, 0]
var trick: Array = []
var trick_seats: Array = []
var leader := 0
var turn := 0
var seen: Array = []
var voids: Array = [[], [], [], []]
var phase := "call1"  # call1, call2, discard, play, trick, hand_end, finished
var result: Dictionary = {}
var target := 10
var selected := -1
var hint_card := -1
var hint_call: Variant = null  # "order", "pass" or a suit index after a calling hint
var why_text := ""
var note := ""
var coach_step := 0
var reduced_motion := false
var four_colour := false
var undo_stack: Array = []
var instant := false  # tests: computer steps run at once
var next_seed := -1
var rng := RandomNumberGenerator.new()
# Records (saved).
var games_played := 0
var games_won := 0
var euchres := 0
var marches := 0
var game_recorded := false
var pending_hand: Variant = null
var last_trick: Dictionary = {}  # {cards, seats, winner} of the last trick collected this hand
var ledger: Array = []  # one entry per finished hand of this game, oldest first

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
	_fonts()
	_load()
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
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 800, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#D3DCEE"), "edge": Color(0, 0, 0, 0.3), "select": AMBER,
		"font": f_num, "radius": 8, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return v is int or v is float


func _int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not _is_num(v):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	var n: Variant = _int_in(v, lo, hi)
	return int(n) if n != null else fallback


func _load() -> void:
	var s := read_data()
	var sc: Variant = s.get("scores")
	if sc is Array and sc.size() == 2 and _int_in(sc[0], 0, 99) != null and _int_in(sc[1], 0, 99) != null:
		scores = [int(sc[0]), int(sc[1])]
	dealer = _int_or(s.get("dealer"), 0, 3, 3)
	hand_no = _int_or(s.get("hand_no"), 1, 999, 1)
	var tg: Variant = s.get("target", 10)
	target = int(tg) if _is_num(tg) and int(tg) in TARGETS else 10
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played", 0), 0, 100000, 0)
	games_won = _int_or(s.get("games_won", 0), 0, games_played, 0)
	euchres = _int_or(s.get("euchres", 0), 0, 100000, 0)
	marches = _int_or(s.get("marches", 0), 0, 100000, 0)
	game_recorded = s.get("game_recorded", false) == true
	pending_hand = s.get("hand")
	ledger = _load_ledger(s.get("ledger"))


func hand_snapshot() -> Dictionary:
	if not phase in PHASES:
		return {}
	return {"hands": hands.duplicate(true), "kitty": kitty.duplicate(), "up": up, "trump": trump,
		"maker": maker, "alone": alone_seat, "go_alone": go_alone, "tricks": tricks.duplicate(),
		"trick": trick.duplicate(), "trick_seats": trick_seats.duplicate(), "leader": leader,
		"turn": turn, "seen": seen.duplicate(), "voids": voids.duplicate(true), "phase": phase,
		"last_trick": last_trick.duplicate(true)}


func _card_list(v: Variant, lo: int = 0, hi: int = R.DECK_SIZE - 1) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = _int_in(x, lo, hi)
		if n == null:
			return null
		out.append(n)
	return out


## Puts back a hand saved by hand_snapshot(). Any doubt returns false and a fresh hand is dealt.
func _restore_hand(h: Variant) -> bool:
	if not (h is Dictionary) or R.winner(scores, target) >= 0:
		return false
	var ph: Variant = h.get("phase")
	if not ph in PHASES:
		return false
	var hv: Variant = h.get("hands")
	if not (hv is Array) or hv.size() != 4:
		return false
	var new_hands: Array = []
	for x in hv:
		var cl: Variant = _card_list(x)
		if cl == null or cl.size() > R.HAND_SIZE + 1:
			return false
		new_hands.append(cl)
	var kt: Variant = _card_list(h.get("kitty"))
	var tr: Variant = _card_list(h.get("trick"))
	var ts: Variant = _card_list(h.get("trick_seats"), 0, 3)
	var sn: Variant = _card_list(h.get("seen"))
	var tv: Variant = _card_list(h.get("tricks"), 0, 5)
	var vv: Variant = h.get("voids")
	var u: Variant = _int_in(h.get("up"), 0, R.DECK_SIZE - 1)
	var tp: Variant = _int_in(h.get("trump"), -1, 3)
	var mk: Variant = _int_in(h.get("maker"), -1, 3)
	var al: Variant = _int_in(h.get("alone"), -1, 3)
	var ld: Variant = _int_in(h.get("leader"), 0, 3)
	var tn: Variant = _int_in(h.get("turn"), 0, 3)
	if null in [kt, tr, ts, sn, tv, u, tp, mk, al, ld, tn] or tv.size() != 4 or tr.size() != ts.size():
		return false
	if not (vv is Array) or vv.size() != 4 or tr.size() > 4:
		return false
	if (ph == "call1" or ph == "call2") != (int(tp) < 0):
		return false
	var taken := 0
	for t in tv:
		taken += int(t)
	# Every card is in a hand, the kitty or already played; nothing repeats.
	var all: Dictionary = {}
	var count := 0
	for cl in new_hands + [kt, sn]:
		for c in cl:
			all[c] = true
			count += 1
	if all.size() != R.DECK_SIZE or count != R.DECK_SIZE or taken * R.players_in(int(al)) + tr.size() != sn.size():
		return false
	var new_voids: Array = []
	for x in vv:
		var vs: Variant = _card_list(x, 0, 3)
		if vs == null:
			return false
		new_voids.append(vs)
	hands = new_hands
	kitty = kt
	up = int(u)
	trump = int(tp)
	maker = int(mk)
	alone_seat = int(al)
	go_alone = h.get("go_alone", false) == true
	tricks = tv
	trick = tr
	trick_seats = ts
	seen = sn
	voids = new_voids
	last_trick = _valid_last_trick(h.get("last_trick"))
	leader = int(ld)
	turn = int(tn)
	phase = str(ph)
	selected = -1
	hint_card = -1
	hint_call = null
	note = "Welcome back. Your hand is as you left it."
	return true


func persist() -> void:
	save_data({"scores": scores, "dealer": dealer, "hand_no": hand_no, "target": target,
		"coach": coach_step, "reduced_motion": reduced_motion, "four_colour": four_colour,
		"games_played": games_played, "games_won": games_won, "euchres": euchres, "marches": marches,
		"game_recorded": game_recorded, "hand": hand_snapshot(), "ledger": ledger.duplicate(true)})


## The last trick is optional: anything malformed loads as "no trick yet" and the hand still resumes.
func _valid_last_trick(v: Variant) -> Dictionary:
	if not (v is Dictionary) or v.is_empty():
		return {}
	var cards: Variant = _card_list(v.get("cards"))
	var seats: Variant = _card_list(v.get("seats"), 0, 3)
	var winner: Variant = _int_in(v.get("winner"), 0, 3)
	if not (cards is Array) or not (seats is Array) or cards.size() != seats.size():
		return {}
	if cards.size() < 1 or cards.size() > 4 or winner == null or not (int(winner) in seats):
		return {}
	return {"cards": cards, "seats": seats, "winner": int(winner)}


## The ledger is optional: a non-array loads as empty and a bad entry is skipped.
func _load_ledger(v: Variant) -> Array:
	var out: Array = []
	if not (v is Array):
		return out
	for e in v:
		var entry := _valid_ledger_entry(e)
		if not entry.is_empty():
			out.append(entry)
	if out.size() > LEDGER_MAX:
		out = out.slice(out.size() - LEDGER_MAX)
	return out


func _valid_ledger_entry(e: Variant) -> Dictionary:
	if not (e is Dictionary):
		return {}
	var hand: Variant = _int_in(e.get("hand"), 1, 999)
	var trump_v: Variant = _int_in(e.get("trump"), 0, 3)
	var team: Variant = _int_in(e.get("maker_team"), 0, 1)
	var alone: Variant = e.get("alone")
	var delta: Variant = e.get("delta")
	if hand == null or trump_v == null or team == null or not (alone is bool) or not (delta is Array) or delta.size() != 2:
		return {}
	var d0: Variant = _int_in(delta[0], LEDGER_RANGE[0], LEDGER_RANGE[1])
	var d1: Variant = _int_in(delta[1], LEDGER_RANGE[0], LEDGER_RANGE[1])
	if d0 == null or d1 == null:
		return {}
	return {"hand": int(hand), "trump": int(trump_v), "maker_team": int(team), "alone": alone, "delta": [int(d0), int(d1)]}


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
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 17))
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
	return ["You", "West", "Partner", "East"][s]


func calling() -> bool:
	return phase == "call1" or phase == "call2"


## True when the dealer must name trump (everyone passed twice before).
func stuck() -> bool:
	return phase == "call2" and turn == dealer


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
	for i in R.HAND_SIZE * 4:
		hands[(dealer + 1 + i) % 4].append(d[i])
	kitty = d.slice(R.HAND_SIZE * 4)
	up = kitty[0]
	trump = -1
	maker = -1
	alone_seat = -1
	go_alone = false
	hands[0] = R.sorted_hand(hands[0])
	tricks = [0, 0, 0, 0]
	trick = []
	trick_seats = []
	last_trick = {}
	seen = []
	voids = [[], [], [], []]
	turn = R.next_seat(dealer)
	leader = turn
	phase = "call1"
	result = {}
	selected = -1
	hint_card = -1
	hint_call = null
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
	hand_no = 1
	dealer = 3
	game_recorded = false
	ledger = []
	deal()


func toggle_alone() -> void:
	if not calling() or turn != 0:
		return
	go_alone = not go_alone
	Feedback.play("tap", self)
	render()


## You pass in either calling round (not when you are the stuck dealer).
func pass_call() -> void:
	if not calling() or turn != 0 or stuck():
		return
	_push_undo()
	note = "You passed."
	_clear_hint()
	_coach_after_call()
	_pass(0)


## Round one: you order the dealer to pick up the turned card.
func order_up() -> void:
	if phase != "call1" or turn != 0:
		return
	_push_undo()
	_clear_hint()
	_coach_after_call()
	_make_call(0, R.suit(up), go_alone)


## Round two: you name a suit other than the turned one.
func name_suit(s: int) -> void:
	if phase != "call2" or turn != 0 or s < 0 or s > 3 or s == R.suit(up):
		return
	_push_undo()
	_clear_hint()
	_coach_after_call()
	_make_call(0, s, go_alone)


func _clear_hint() -> void:
	hint_call = null
	hint_card = -1


func _coach_after_call() -> void:
	if coach_step == 0:
		coach_step = 1


func _pass(seat: int) -> void:
	if seat == dealer:
		# Round one ends with the dealer; round two never reaches here (the dealer is stuck).
		phase = "call2"
		turn = R.next_seat(dealer)
		note = "%s turned it down." % seat_name(dealer)
	else:
		turn = R.next_seat(seat)
		if seat != 0:
			note = "%s passed." % seat_name(seat)
	persist()
	render()
	_pump()


func _make_call(seat: int, s: int, alone: bool) -> void:
	var round1 := phase == "call1"
	trump = s
	maker = seat
	alone_seat = seat if alone else -1
	go_alone = false
	var who := "You" if seat == 0 else seat_name(seat)
	if round1:
		note = "%s ordered up %s%s." % [who, R.SUIT_WORDS[s], " alone" if alone else ""]
		if R.active(dealer, alone_seat):
			kitty.erase(up)
			hands[dealer].append(up)
			if dealer == 0:
				hands[0] = R.sorted_hand(hands[0], trump)
				phase = "discard"
				turn = 0
				note = "Pick a card to discard."
				Feedback.play("place", self)
				persist()
				render()
				return
			var drop := AI.choose_discard(hands[dealer], trump)
			hands[dealer].erase(drop)
			kitty.append(drop)
	else:
		note = "%s named %s%s." % [who, R.SUIT_WORDS[s], " alone" if alone else ""]
	Feedback.play("place", self)
	_start_play()


## You, as dealer, drop one of six cards.
func discard(c: int) -> void:
	if phase != "discard" or dealer != 0 or not c in hands[0]:
		return
	_push_undo()
	hands[0].erase(c)
	kitty.append(c)
	_clear_hint()
	note = "You discarded %s." % R.name_card(c)
	_start_play()


func _start_play() -> void:
	hands[0] = R.sorted_hand(hands[0], trump)
	leader = R.first_leader(dealer, alone_seat)
	turn = leader
	phase = "play"
	selected = -1
	persist()
	render()
	_pump()


func tap_card(c: int) -> void:
	if not c in hands[0] or turn != 0:
		return
	if phase == "discard":
		if selected == c:
			discard(c)
			return
		selected = c
		Feedback.play("tap", self)
		render()
		return
	if phase != "play":
		return
	var why := R.illegal_reason(hands[0], trick, trump, c)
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
	if selected < 0:
		return
	if phase == "discard":
		discard(selected)
	else:
		play_human(selected)


func play_human(c: int) -> void:
	if phase != "play" or turn != 0 or not c in R.legal(hands[0], trick, trump):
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
	if not trick.is_empty():
		var led := R.eff_suit(trick[0], trump)
		if R.eff_suit(c, trump) != led and not led in voids[seat]:
			voids[seat].append(led)
	hands[seat].erase(c)
	trick.append(c)
	trick_seats.append(seat)
	seen.append(c)
	selected = -1
	Feedback.play("place", self)
	if trick.size() == R.players_in(alone_seat):
		phase = "trick"
		var w := trick_winner()
		note = "%s won the trick." % ("You" if w == 0 else seat_name(w))
	else:
		turn = R.next_active(seat, alone_seat)
		if turn == 0:
			note = "Your turn."


func trick_winner() -> int:
	return trick_seats[R.winning_index(trick, trump)] if not trick.is_empty() else -1


## True when a trick was collected this hand, so the last-trick peek has something to show.
func can_peek() -> bool:
	return not last_trick.is_empty()


func tricks_played() -> int:
	var n := 0
	for t in tricks:
		n += int(t)
	return n


## Clears a finished trick to its winner and moves on.
func collect() -> void:
	if phase != "trick":
		return
	var w := trick_winner()
	tricks[w] += 1
	last_trick = {"cards": trick.duplicate(), "seats": trick_seats.duplicate(), "winner": w}
	layout.collect(trick.duplicate(), w)
	trick = []
	trick_seats = []
	leader = w
	turn = w
	if coach_step == 2:
		coach_step = 3
	if tricks_played() == R.HAND_SIZE:
		_end_hand()
		return
	phase = "play"
	note = "Your lead." if w == 0 else "%s leads." % seat_name(w)
	persist()
	render()


func _end_hand() -> void:
	result = R.score_hand(tricks, maker, alone_seat >= 0)
	var before := scores.duplicate()
	for t in 2:
		scores[t] = clampi(int(scores[t]) + int(result["delta"][t]), 0, 99)
	result["before"] = before
	result["tricks"] = tricks.duplicate()
	result["maker"] = maker
	result["trump"] = trump
	result["alone"] = alone_seat
	ledger.append({"hand": hand_no, "trump": trump, "maker_team": int(result["maker_team"]),
		"alone": alone_seat >= 0, "delta": [int(result["delta"][0]), int(result["delta"][1])]})
	if ledger.size() > LEDGER_MAX:
		ledger = ledger.slice(ledger.size() - LEDGER_MAX)
	if result["euchred"] and int(result["maker_team"]) == 1:
		euchres += 1
	if result["march"] and int(result["maker_team"]) == 0:
		marches += 1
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
		"call1", "call2":
			return AI_CALL_S if turn != 0 else -1.0
		"play":
			return AI_PLAY_S if turn != 0 else -1.0
		"trick":
			return TRICK_PAUSE_S
	return -1.0


func _auto_step() -> void:
	match phase:
		"call1":
			if turn != 0:
				var c: Dictionary = AI.round1(hands[turn], turn, dealer, up)
				if c["call"]:
					_make_call(turn, R.suit(up), c["alone"])
				else:
					_pass(turn)
		"call2":
			if turn != 0:
				var c: Dictionary = AI.round2(hands[turn], turn, R.suit(up), turn == dealer)
				if c["call"]:
					_make_call(turn, c["suit"], c["alone"])
				else:
					_pass(turn)
		"play":
			if turn != 0:
				_play(turn, AI.choose(context(turn))["card"])
				persist()
		"trick":
			collect()


func context(seat: int) -> Dictionary:
	return {"hand": hands[seat], "seat": seat, "trick": trick, "trick_seats": trick_seats, "trump": trump,
		"maker": maker, "alone": alone_seat, "tricks": tricks, "seen": seen, "voids": voids}


# ── hint and undo ───────────────────────────────────────────────────────────
func hint() -> void:
	if turn != 0:
		return
	match phase:
		"call1":
			var h: Dictionary = AI.round1(hands[0], 0, dealer, up)
			hint_call = "order" if h["call"] else "pass"
			go_alone = h["alone"]
			why_text = ("Order up. " if h["call"] else "Pass. ") + str(h["reason"])
			note = "Hint: order up." if h["call"] else "Hint: pass."
		"call2":
			var h: Dictionary = AI.round2(hands[0], 0, R.suit(up), stuck())
			hint_call = int(h["suit"]) if h["call"] else "pass"
			go_alone = h["alone"]
			why_text = ("Name %s. " % R.SUIT_WORDS[h["suit"]] if h["call"] else "Pass. ") + str(h["reason"])
			note = "Hint: name %s." % R.SUIT_WORDS[h["suit"]] if h["call"] else "Hint: pass."
		"discard":
			hint_card = AI.choose_discard(hands[0], trump)
			selected = hint_card
			why_text = "Discard %s: keep trumps and aces, and try to empty a suit." % R.name_card(hint_card)
			note = "Hint: discard %s." % R.name_card(hint_card)
		"play":
			var p: Dictionary = AI.choose(context(0))
			hint_card = p["card"]
			selected = hint_card
			why_text = "%s: %s" % [R.call_name(hint_card, trump), p["reason"]]
			note = "Hint: %s." % R.name_card(hint_card)
		_:
			return
	Feedback.play("chime", self)
	render()


func can_hint() -> bool:
	return turn == 0 and phase in ["call1", "call2", "discard", "play"] and R.active(0, alone_seat)


func _push_undo() -> void:
	undo_stack.append(hand_snapshot())
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and phase in PHASES


func undo() -> void:
	if not can_undo():
		return
	step_timer.stop()
	var snap: Dictionary = undo_stack.pop_back()
	_restore_hand(snap)
	note = "Undone."
	persist()
	Feedback.play("page", self)
	render()
	_pump()


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if phase == "finished":
		var w := R.winner(scores, target)
		return "%s won %d–%d." % ["Your team" if w == 0 else "Them", scores[w], scores[1 - w]]
	if coach_step < COACH.size():
		var show := false
		match coach_step:
			0:
				show = phase == "call1" and turn == 0
			_:
				show = phase == "play" and turn == 0
		if show:
			return COACH[coach_step]
	match phase:
		"call1", "call2":
			if turn != 0:
				return "%s is deciding." % seat_name(turn)
			if stuck():
				return "Everyone passed: you must name trump."
			if note != "" and (note.begins_with("Hint") or note == "Undone."):
				return note
			return "Order up or pass." if phase == "call1" else "Name trump or pass."
		"discard":
			return note if note.begins_with("Hint") else "Pick a card to discard."
		"hand_end":
			return "Hand over."
	if not R.active(0, alone_seat) and phase == "play":
		return "Partner is going alone. You sit out."
	return note if note != "" else ("Your turn." if turn == 0 else "%s to play." % seat_name(turn))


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
	f.pressed.connect(tap_card.bind(c))
	table.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	sheets.close_sheets()
	step_timer.stop()
	scores = [0, 0]
	hand_no = 1
	dealer = 3
	coach_step = COACH.size()
	game_recorded = false
	ledger = []
	next_seed = seed_value
	instant = true
	deal()


## Plays your turns by hint until `stop` says so.
func _qa_auto(stop: Callable) -> void:
	var guard := 0
	while not stop.call() and guard < 120:
		guard += 1
		if phase == "hand_end" or phase == "finished":
			return
		if turn == 0 and phase in ["call1", "call2"]:
			hint()
			if hint_call is String and hint_call == "order":
				order_up()
			elif hint_call is int:
				name_suit(hint_call)
			else:
				pass_call()
		elif phase == "discard":
			hint()
			discard(hint_card)
		elif phase == "play" and turn == 0:
			play_human(AI.choose(context(0))["card"])
		elif phase == "trick":
			collect()
		else:
			_pump()


func qa_mode(mode: String) -> void:
	match mode:
		"call":
			# A deal where you are first to call, with a hint shown.
			for s in range(3, 60):
				qa_reset(s)
				if phase == "call1" and turn == 0:
					break
			hint()
		"mid":
			for s in range(7, 60):
				qa_reset(s)
				_qa_auto(func() -> bool: return phase == "play" and turn == 0 and trick.size() >= 2 and tricks_played() >= 1)
				if phase == "play" and turn == 0 and trick.size() >= 2:
					break
			hint()
		"hand":
			for s in range(9, 60):
				qa_reset(s)
				_qa_auto(func() -> bool: return false)
				if phase == "hand_end" and int(result["maker_team"]) == 0 and not result["euchred"]:
					break
		"win":
			qa_reset(3)
			scores = [10, 7]
			phase = "finished"
			_record_game()
			render()
			sheets.show_win()
		"last":
			qa_reset(7)
			_qa_auto(func() -> bool: return phase == "play" and turn == 0 and tricks_played() >= 2 and trick.is_empty())
			render()
			sheets.open_last_trick()
		"ledger":
			qa_reset(9)
			for i in 4:
				_qa_auto(func() -> bool: return false)
				if phase == "hand_end":
					next_hand()
			_qa_auto(func() -> bool: return phase == "play" and turn == 0)
			sheets.open_menu()
		"help":
			qa_reset(7)
			_qa_auto(func() -> bool: return phase == "play" and turn == 0)
			hint()
			sheets.open_help()
	instant = false
	render()
