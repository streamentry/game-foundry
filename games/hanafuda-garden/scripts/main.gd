extends Control
## Hanafuda Garden: presentation and flow. Rules live in rules.gd (frozen).
## Identity: lacquered veranda, green mat, washi cards drawn from shapes. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const FlowerCard = preload("res://scripts/flower_card.gd")
const Guide = preload("res://scripts/guide.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

# ── tokens (DESIGN.md) ──────────────────────────────────────────────────────
const VERANDA := Color("#2B2622")
const VERANDA_LIFT := Color("#3A332E")
const MAT := Color("#3E5B4A")
const WASHI := Color("#FBF5E9")
const SUMI := Color("#211E1B")
const GOLD_LEAF := Color("#D2AE5C")
const PAPER_TEXT := Color("#F2EADB")
const MUTED_TEXT := Color("#D9CFBD")
const SHEET_MUTED := Color("#4A4540")
const RULE := Color("#B8AE9C")
const PETALS := [Color("#D98AA0"), Color("#D2AE5C"), Color("#FBF5E9")]

const SAVE := "user://playtest_v1.json"
const ROUNDS := 6
const SLOTS := 8
const COLUMNS := 4
## Rises with every store build; the store's review request is made at most once per release.
const RELEASE := 10
## A finished round has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS := 2.5
const COACH := [
	"Play a card that shares a month with a card on the table to capture it.",
	"Then a card is drawn from the deck. It captures the same way.",
]
const HOW_TO := "Each card shows its month and its category. Play a card that shares a month with a card on the table to capture it. Then draw from the deck and capture the same way. Make a set to score: stop to take the points, or say Koi-koi to play on. Six rounds; the higher score wins. Practice rules: no sake-view or multiplier variants."

# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0]
var round_index := 0
var hands: Array = [[], []]
var table: Array = []
var deck: Array = []
var captured: Array = [[], []]
var previous := 0
var phase := "play"
var pending := -1
var from_draw := false
var selected := -1
var note := ""
var turn_log := ""
var coach_step := 0
var reduced_motion := false
var _resume: Dictionary = {}
var _live: Dictionary = {}
var matches_played := 0
var matches_won := 0
var best_total := 0
var best_round := 0

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var review := ReviewBridge.new()
var _review_rest := Timer.new()
var _round_sheet: Control  # the round-end card, while it is up
var f_display: Font
var f_ui: Font
var f_bold: Font
var page: VBoxContainer
var scroll: ScrollContainer
var round_line: Label
var you_panel: PanelContainer
var you_score: Label
var you_pile: Label
var you_near: Label
var cpu_score: Label
var cpu_pile: Label
var cpu_count: Label
var cpu_backs: Array = []
var table_panel: PanelContainer
var table_caption: Label
var table_cards: Array = []
var hand_caption: Label
var suggest_key: Button
var hand_cards: Array = []
var strip: PanelContainer
var strip_label: Label
var coach_ok: Button
var decision: VBoxContainer
var stop_key: Button
var stop_line: Label
var koi_key: Button
var sheet_layer: Control
var fx_layer: Control


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	review.load_state()
	_review_rest.one_shot = true
	_review_rest.wait_time = REVIEW_REST_SECONDS
	_review_rest.timeout.connect(_ask_for_review)
	add_child(_review_rest)
	if _resume.is_empty():
		deal()
	else:
		resume_live(_resume)
	Display.watch(self)


func _fonts() -> void:
	f_display = Look.font("res://fonts/Fraunces-Variable.ttf", 600, {"SOFT": 100})
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_bold = Look.font("res://fonts/Manrope-Variable.ttf", 700)


# ── persistence ─────────────────────────────────────────────────────────────
static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v)):
		var n := int(v)
		if n >= lo and n <= hi:
			return n
	return fallback


func _load() -> void:
	var s := read_data()
	var a: Variant = s.get("scores")
	if a is Array and a.size() == 2:
		scores = [_whole(a[0], 0, 999, 0), _whole(a[1], 0, 999, 0)]
	round_index = _whole(s.get("round", 0), 0, ROUNDS, 0)
	coach_step = _whole(s.get("coach", 0 if s.is_empty() else COACH.size()), 0, COACH.size(), COACH.size())
	reduced_motion = s.get("reduced_motion", false) == true
	matches_played = _whole(s.get("matches", 0), 0, 99999, 0)
	matches_won = _whole(s.get("wins", 0), 0, 99999, 0)
	best_total = _whole(s.get("best_total", 0), 0, 99999, 0)
	best_round = _whole(s.get("best_round", 0), 0, 99999, 0)
	var live: Variant = s.get("live")
	if valid_live(live) and round_index < ROUNDS:
		_resume = _normalize_live(live)


## Writes the save. The live round is kept only while a turn is stable (play or decision).
func persist() -> void:
	var state := {"scores": scores, "round": round_index, "coach": coach_step, "reduced_motion": reduced_motion, "matches": matches_played, "wins": matches_won, "best_total": best_total, "best_round": best_round}
	if (phase == "play" or phase == "decision") and round_index < ROUNDS:
		_live = _live_snapshot()
	elif phase != "match" or round_index >= ROUNDS:
		_live = {}
	# Mid-turn (match choice) saves keep the last stable snapshot.
	if not _live.is_empty():
		state["live"] = _live
	save_data(state)


func _live_snapshot() -> Dictionary:
	return {
		"hands": [hands[0].duplicate(), hands[1].duplicate()],
		"table": table.duplicate(),
		"deck": deck.duplicate(),
		"captured": [captured[0].duplicate(), captured[1].duplicate()],
		"previous": previous,
		"phase": phase,
	}


static func valid_live(v: Variant) -> bool:
	return _normalize_live(v) != null


## Returns the live round with int arrays, or null when anything is off.
static func _normalize_live(v: Variant) -> Variant:
	if not (v is Dictionary):
		return null
	var d: Dictionary = v
	var hands_ok: Variant = _pair(d.get("hands"), SLOTS)
	var captured_ok: Variant = _pair(d.get("captured"), 48)
	var table_ok: Variant = _ids(d.get("table"), 24)
	var deck_ok: Variant = _ids(d.get("deck"), 48)
	var previous_ok := _whole(d.get("previous"), 0, 99, -1)
	var phase_ok: Variant = d.get("phase")
	if hands_ok == null or captured_ok == null or table_ok == null or deck_ok == null or previous_ok < 0:
		return null
	if not (phase_ok == "play" or phase_ok == "decision"):
		return null
	if not _ids_unique_all(hands_ok, table_ok, deck_ok, captured_ok):
		return null
	# The player always moves first, so a play state has equal hands and a decision state is one card behind.
	if phase_ok == "play" and (hands_ok[0].is_empty() or hands_ok[0].size() != hands_ok[1].size()):
		return null
	if phase_ok == "decision" and (hands_ok[0].is_empty() or hands_ok[1].size() != hands_ok[0].size() + 1 or R.yaku(captured_ok[0])["points"] <= previous_ok):
		return null
	return {"hands": hands_ok, "table": table_ok, "deck": deck_ok, "captured": captured_ok, "previous": previous_ok, "phase": phase_ok}


static func _pair(v: Variant, max_size: int) -> Variant:
	if not (v is Array) or v.size() != 2:
		return null
	var a: Variant = _ids(v[0], max_size)
	var b: Variant = _ids(v[1], max_size)
	if a == null or b == null:
		return null
	return [a, b]


static func _ids(v: Variant, max_size: int) -> Variant:
	if not (v is Array) or v.size() > max_size:
		return null
	var out: Array = []
	for x in v:
		var n := _whole(x, 0, 47, -1)
		if n < 0:
			return null
		out.append(n)
	return out


## True when every card id 0..47 appears exactly once across all piles.
static func _ids_unique_all(hands_ok: Array, table_ok: Array, deck_ok: Array, captured_ok: Array) -> bool:
	var seen := {}
	for group in [hands_ok[0], hands_ok[1], table_ok, deck_ok, captured_ok[0], captured_ok[1]]:
		for id in group:
			if seen.has(id):
				return false
			seen[id] = true
	return seen.size() == 48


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


# ── layout (built once; render() updates) ───────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = VERANDA
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.BLACK, 0.12, 128, 5))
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
	page.add_theme_constant_override("separation", 6)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_scores()
	_build_computer()
	_build_table()
	_build_hand()
	_build_strip()
	_build_decision()
	fx_layer = _layer()
	sheet_layer = _layer()
	_fit_cards()
	get_viewport().size_changed.connect(_fit_cards)


## Cards scale with the phone width (4 across, 64 pt minimum); backs fit beside the label.
func _fit_cards() -> void:
	var vw := get_viewport_rect().size.x
	var w := clampf(floorf((vw - 76.0) / COLUMNS), 64.0, 82.0)
	for c in table_cards + hand_cards:
		c.fit(w)
	var back := clampf(floorf((vw - 36.0 - 92.0 - 21.0) / SLOTS), 22.0, 30.0)
	for c in cpu_backs:
		c.custom_minimum_size = Vector2(back, roundf(back * 1.45))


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
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var title := Look.label(titles, "Hanafuda Garden", f_display, 28, PAPER_TEXT)
	title.accessibility_name = "Hanafuda Garden"
	round_line = Look.label(titles, "", f_ui, 16, MUTED_TEXT)
	var menu := _button(head, "Menu", _open_menu, "quiet", 18)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu.custom_minimum_size = Vector2(88, 48)


func _build_scores() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var you := _score_panel(row, "You", true)
	you_panel = you[0]
	you_score = you[1]
	you_pile = you[2]
	you_near = you[3]
	var cpu := _score_panel(row, "Garden Keeper")
	cpu_score = cpu[1]
	cpu_pile = cpu[2]


func _score_panel(parent: Node, who: String, with_near: bool = false) -> Array:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(VERANDA_LIFT, 12, Color(1, 1, 1, 0.14), 1, Color(0, 0, 0, 0.2), 6, Vector2(0, 3), Vector4(8, 4, 8, 4)))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	Look.label(top, who, f_bold, 16, MUTED_TEXT)
	var score := Look.label(top, "0", f_display, 26, PAPER_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, false)
	score.size_flags_horizontal = Control.SIZE_SHRINK_END
	var pile := Look.label(v, "", f_ui, 16, MUTED_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	var near: Label = null
	if with_near:
		near = Look.label(v, "", f_ui, 16, MUTED_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		near.visible = false
	return [panel, score, pile, near]


func _build_computer() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var who := VBoxContainer.new()
	who.custom_minimum_size = Vector2(84, 0)
	row.add_child(who)
	Look.label(who, "Computer", f_bold, 16, MUTED_TEXT)
	cpu_count = Look.label(who, "", f_ui, 16, MUTED_TEXT)
	var backs := HBoxContainer.new()
	backs.add_theme_constant_override("separation", 3)
	row.add_child(backs)
	for i in SLOTS:
		var c := FlowerCard.new()
		c.setup(f_bold)
		c.set_back()
		c.disabled = true
		backs.add_child(c)
		cpu_backs.append(c)


func _build_table() -> void:
	table_panel = PanelContainer.new()
	table_panel.add_theme_stylebox_override("panel", Look.box(MAT, 16, Color(1, 1, 1, 0.16), 1, Color(0, 0, 0, 0.3), 12, Vector2(0, 5), Vector4(8, 6, 8, 8)))
	page.add_child(table_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	table_panel.add_child(v)
	table_caption = Look.label(v, "", f_bold, 18, PAPER_TEXT)
	var grid := _grid()
	v.add_child(grid)
	for i in SLOTS:
		table_cards.append(_card(grid, _on_table_slot.bind(i)))


func _build_hand() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(Color("#332E29"), 16, Color(1, 1, 1, 0.1), 1, Color(0, 0, 0, 0.3), 10, Vector2(0, 4), Vector4(8, 6, 8, 8)))
	page.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	hand_caption = Look.label(head, "", f_bold, 18, PAPER_TEXT)
	hand_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	suggest_key = _button(head, "Suggest", suggest_card, "quiet", 16)
	suggest_key.custom_minimum_size = Vector2(112, 48)
	suggest_key.size_flags_horizontal = Control.SIZE_SHRINK_END
	var grid := _grid()
	v.add_child(grid)
	for i in SLOTS:
		hand_cards.append(_card(grid, _on_hand_slot.bind(i)))


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = COLUMNS
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	return g


func _card(parent: Node, on_press: Callable) -> Node:
	var c := FlowerCard.new()
	c.setup(f_bold)
	c.pressed.connect(on_press)
	parent.add_child(c)
	return c


func _build_strip() -> void:
	strip = PanelContainer.new()
	strip.add_theme_stylebox_override("panel", Look.box(WASHI, 12, GOLD_LEAF, 2, Color(0, 0, 0, 0.3), 6, Vector2(0, 3), Vector4(12, 8, 12, 8)))
	page.add_child(strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	strip.add_child(row)
	strip_label = Look.label(row, "", f_ui, 18, SUMI)
	strip_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_ok = _button(row, "Got it", _advance_coach, "ink", 16)
	coach_ok.custom_minimum_size = Vector2(84, 44)
	coach_ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	coach_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_decision() -> void:
	decision = VBoxContainer.new()
	decision.add_theme_constant_override("separation", 6)
	decision.visible = false
	page.add_child(decision)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	decision.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	stop_key = _button(left, "Stop", stop_now, "gold", 20)
	stop_key.custom_minimum_size.y = 56
	stop_line = Look.label(left, "", f_ui, 16, PAPER_TEXT)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	koi_key = _button(right, "Koi-koi", koi_koi, "mat", 20)
	koi_key.custom_minimum_size.y = 56
	Look.label(right, "Play on for more. If the computer scores first, you get nothing.", f_ui, 16, PAPER_TEXT)


## Dressed button used everywhere. kind: quiet, gold, mat (dark surfaces) or ink, paper (sheets).
func _button(parent: Node, text: String, cb: Callable, kind: String = "quiet", px: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := VERANDA_LIFT
	var edge := Color(1, 1, 1, 0.22)
	var ink := PAPER_TEXT
	var ring := GOLD_LEAF
	match kind:
		"gold":
			fill = GOLD_LEAF
			edge = Color("#8E6E2A")
			ink = SUMI
		"mat":
			fill = MAT
			edge = Color(1, 1, 1, 0.3)
		"ink":
			fill = SUMI
			edge = Color("#000000")
			ink = WASHI
			ring = SUMI
		"paper":
			fill = WASHI
			edge = Color(SUMI, 0.45)
			ink = SUMI
			ring = SUMI
	Look.dress(b, {
		"normal": Look.key(fill, 12, edge, 2),
		"hover": Look.key(fill.lightened(0.1), 12, edge, 2),
		"pressed": Look.box(fill.darkened(0.12), 12, edge, 1),
		"disabled": Look.box(fill.darkened(0.25), 12, edge, 1),
		"focus": Look.focus_ring(ring, 12),
		"ink": ink,
		"ink_disabled": MUTED_TEXT.darkened(0.3),
	}, f_bold, px)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


# ── deal and rounds ─────────────────────────────────────────────────────────
func restart() -> void:
	_close_sheets()
	scores = [0, 0]
	round_index = 0
	persist()
	deal()


func deal() -> void:
	_close_sheets()
	if round_index >= ROUNDS:
		phase = "finished"
		note = "Six rounds complete. " + ("A tie." if scores[0] == scores[1] else ("You win the garden." if scores[0] > scores[1] else "The computer wins this match."))
		render()
		_match_end()
		return
	for attempt in range(100):
		deck = R.deck()
		deck.shuffle()
		hands = [[], []]
		captured = [[], []]
		table = []
		for i in range(8):
			hands[0].append(deck.pop_back())
			hands[1].append(deck.pop_back())
			table.append(deck.pop_back())
		if R.valid_deal(table):
			break
	previous = 0
	phase = "play"
	pending = -1
	from_draw = false
	selected = -1
	turn_log = ""
	note = "Choose a card from your hand. Tap it once to preview, then again to play."
	render()
	persist()
	motion.stagger_in(_visible(hand_cards))
	motion.stagger_in(_visible(table_cards))


func next_round() -> void:
	if phase == "round_end":
		deal()


## Restores a saved live round. Used instead of deal() when the save holds a valid one.
func resume_live(v: Dictionary) -> void:
	hands = v["hands"]
	table = v["table"]
	deck = v["deck"]
	captured = v["captured"]
	previous = v["previous"]
	phase = v["phase"]
	pending = -1
	from_draw = false
	selected = -1
	turn_log = ""
	_live = _live_snapshot()
	note = "Round resumed. Your move." if phase == "play" else "Round resumed. Choose Stop or Koi-koi."
	render()


func finish_round(p: int, points: int, why: String) -> void:
	if p >= 0:
		scores[p] += points
	if p == 0:
		best_round = maxi(best_round, points)
	round_index += 1
	if round_index == ROUNDS:
		# Runs once per match: the last round has just ended.
		matches_played += 1
		if scores[0] > scores[1]:
			matches_won += 1
		best_total = maxi(best_total, scores[0])
	phase = "round_end"
	persist()
	note = why
	render()
	_show_round_end()
	_round_finished()


## Every finished round counts, won, lost or drawn. Only counts and days are kept, on the device.
func _round_finished() -> void:
	review.record_completion(review.completions() + 1)
	_review_rest.start()


## A tap or key means the player is busy; the request then waits for the next finished round.
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_review_rest.stop()


## The store's own review prompt, only at a pause over a finished round (foundry/review_gate.gd):
## the round-end card is on screen, not the Menu or anything else.
func _ask_for_review() -> void:
	if phase == "round_end" and is_instance_valid(_round_sheet) and _round_sheet.is_visible_in_tree():
		review.maybe_request_review(RELEASE, true)


## Gentle note for a win count that lands on a milestone; "" otherwise.
static func milestone_text(wins: int) -> String:
	match wins:
		1:
			return "Your first garden won."
		5:
			return "Your fifth garden won."
		10:
			return "Ten gardens won."
		25:
			return "Twenty-five gardens won."
		50:
			return "Fifty gardens won."
	return ""


## Lifetime record line for the summary and menu; "" before the first finished match.
func records_text() -> String:
	if matches_played == 0:
		return ""
	return "Gardens won %d of %d · Best total %d · Best round %d" % [matches_won, matches_played, best_total, best_round]


func _on_hand_slot(i: int) -> void:
	if i < hands[0].size():
		tap_hand(hands[0][i])


func _on_table_slot(i: int) -> void:
	if i < table.size():
		choose_match(table[i])


## First tap previews the card and its matches; second tap plays it.
func tap_hand(c: int) -> void:
	if phase != "play" or not c in hands[0]:
		return
	if selected == c:
		human_card(c)
		return
	selected = c
	var m := R.matches(c, table)
	if m.is_empty():
		note = "%s has no partner on the table. Tap again to play it." % _short(c)
	else:
		note = "%s matches %d on the table. Tap again to play it." % [_short(c), m.size()]
	motion.press(hand_cards[hands[0].find(c)])
	render()


## Previews the best card to play. Never plays it: the player taps again to commit.
func suggest_card() -> void:
	if phase != "play" or hands[0].is_empty():
		return
	var s := Guide.suggest(hands[0], table)
	selected = s["card"]
	note = s["reason"] + " Tap it to play, or choose another card."
	motion.press(hand_cards[hands[0].find(selected)])
	render()


func human_card(c: int) -> void:
	if phase != "play" or not c in hands[0]:
		return
	if coach_step < COACH.size():
		_set_coach(coach_step + 1)
	hands[0].erase(c)
	selected = -1
	from_draw = false
	turn_log = "You played %s." % _plant(c)
	human_capture(c)


func human_capture(c: int) -> void:
	var m := R.matches(c, table)
	if m.size() == 2:
		phase = "match"
		pending = c
		note = "Choose which %s to take. The gold cards match." % _plant(c)
		render()
		return
	R.capture(c, table, captured[0])
	after_capture()


func choose_match(c: int) -> void:
	if phase != "match":
		return
	if not R.capture(pending, table, captured[0], c):
		var i := table.find(c)
		if i >= 0 and i < table_cards.size():
			motion.shake(table_cards[i], 6.0)
		note = "%s does not share a month with %s. Choose one of the gold cards." % [_plant(c), _plant(pending)]
		render()
		return
	pending = -1
	after_capture()


func after_capture() -> void:
	if not from_draw and not deck.is_empty():
		from_draw = true
		var d: int = deck.pop_back()
		turn_log += " Drew %s." % _plant(d)
		human_capture(d)
		return
	var y := R.yaku(captured[0])
	if y["points"] > previous:
		if hands[0].is_empty():
			finish_round(0, y["points"], "Final hand: %s." % ", ".join(y["sets"]))
			return
		_enter_decision(y)
		return
	cpu_turn(turn_log)


func _enter_decision(y: Dictionary) -> void:
	phase = "decision"
	persist()
	_set_coach(COACH.size())
	note = "Yaku: %s." % ", ".join(y["sets"])
	render()
	motion.sweep([you_panel], Color(1.0, 0.93, 0.7))


func stop_now() -> void:
	if phase != "decision":
		return
	var y := R.yaku(captured[0])
	finish_round(0, y["points"], "You scored %d: %s." % [y["points"], ", ".join(y["sets"])])


func koi_koi() -> void:
	if phase != "decision":
		return
	previous = R.yaku(captured[0])["points"]
	for c in table_cards:
		if c.visible:
			motion.pulse(c, 0.04)
	cpu_turn("Koi-koi. The round goes on.")


func cpu_turn(prefix: String = "") -> void:
	var said := ""
	if not hands[1].is_empty():
		var c: int = R.choose_card(hands[1], table)
		hands[1].erase(c)
		var before: int = captured[1].size()
		R.capture(c, table, captured[1], R.choose_match(c, table))
		if not deck.is_empty():
			var d: int = deck.pop_back()
			R.capture(d, table, captured[1], R.choose_match(d, table))
		var took: int = captured[1].size() - before
		said = " Computer played %s%s." % [_plant(c), (", took %d" % took) if took > 0 else ""]
		var y := R.yaku(captured[1])
		if y["points"] > 0:
			finish_round(1, y["points"], "Computer stopped: %s." % ", ".join(y["sets"]))
			return
	if hands[0].is_empty() and hands[1].is_empty():
		finish_round(-1, 0, "No further yaku. Round drawn.")
		return
	phase = "play"
	persist()
	note = (prefix + said + " Your move.").strip_edges()
	render()


func _match_end() -> void:
	if not is_inside_tree():
		return
	if scores[0] > scores[1] and not motion.reduced_motion:
		motion.celebrate(fx_layer, table_panel.get_global_rect().get_center(), PETALS)
	var wait := 0.0 if motion.reduced_motion else 0.75
	get_tree().create_timer(wait).timeout.connect(_show_summary)


func _set_coach(n: int) -> void:
	coach_step = n
	persist()


func _advance_coach() -> void:
	_set_coach(mini(coach_step + 1, COACH.size()))
	render()


# ── render: update the persistent nodes only ────────────────────────────────
func render() -> void:
	var sets: Array = R.yaku(captured[0])["sets"]
	if phase == "finished":
		round_line.text = "Match complete"
	elif phase == "decision":
		round_line.text = "Yaku: %s" % ", ".join(sets)
	else:
		round_line.text = "Round %d of %d · %d cards in the deck" % [mini(round_index + 1, ROUNDS), ROUNDS, deck.size()]
	you_score.text = str(scores[0])
	you_pile.text = _pile(captured[0])
	you_near.text = Guide.nearest_text(captured[0])
	you_near.visible = you_near.text != ""
	cpu_score.text = str(scores[1])
	cpu_pile.text = _pile(captured[1])
	cpu_count.text = "%d hidden" % hands[1].size()
	for i in SLOTS:
		cpu_backs[i].visible = i < hands[1].size()
	var preview: Array = []
	if phase == "play" and selected >= 0:
		preview = R.matches(selected, table)
	elif phase == "match":
		preview = R.matches(pending, table)
	for i in SLOTS:
		var t = table_cards[i]
		t.visible = i < table.size()
		if t.visible:
			var id: int = table[i]
			var hit: bool = id in preview
			t.set_card(id)
			t.ring = hit
			t.dimmed = phase == "match" and not hit
			t.disabled = phase != "match"
	table_caption.text = "On the table · %d" % table.size()
	for i in SLOTS:
		var h = hand_cards[i]
		h.visible = i < hands[0].size()
		if h.visible:
			var hid: int = hands[0][i]
			h.set_card(hid)
			h.lifted = phase == "play" and hid == selected
			h.dimmed = phase != "play"
			h.disabled = phase != "play"
	hand_caption.text = "Your hand · %d" % hands[0].size()
	# Always shown so the hand row never changes height; usable only on your move.
	suggest_key.disabled = phase != "play" or hands[0].is_empty()
	var coaching := phase == "play" and coach_step < COACH.size() and selected < 0
	strip_label.text = COACH[coach_step] if coaching else note
	coach_ok.visible = coaching
	strip.visible = phase != "decision"
	decision.visible = phase == "decision"
	if phase == "decision":
		var pts: int = R.yaku(captured[0])["points"]
		stop_key.text = "Stop · +%d" % pts
		stop_line.text = "Score %d now and end the round." % pts


# ── sheets: round end, match end, menu ──────────────────────────────────────
func _close_sheets() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _sheet(bottom: bool, dismissable: bool = true) -> VBoxContainer:
	_close_sheets()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.07, 0.06, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if dismissable and e is InputEventMouseButton and e.pressed:
			_close_sheets())
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(WASHI, 18, Color(0, 0, 0, 0.2), 1, Color(0, 0, 0, 0.35), 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 10
		panel.offset_right = -10
		panel.offset_bottom = -10
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(get_viewport_rect().size.x - 32, 380), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if not motion.reduced_motion and is_inside_tree():
		panel.modulate.a = 0.0
		create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _show_round_end() -> void:
	var v := _sheet(false, false)
	_round_sheet = v
	var last := round_index >= ROUNDS
	Look.label(v, "Round %d complete" % round_index, f_display, 28, SUMI, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, "You %d · Computer %d" % [scores[0], scores[1]], f_bold, 22, SUMI, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, note, f_ui, 18, SHEET_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := _button(v, "See the result" if last else "Next round", next_round, "ink", 20)
	nx.custom_minimum_size.y = 56
	nx.grab_focus()
	_button(v, "Restart match", restart, "paper")


func _show_summary() -> void:
	if phase != "finished" or not is_inside_tree():
		return
	var v := _sheet(false, false)
	var won: bool = scores[0] > scores[1]
	Look.label(v, "Match complete", f_display, 30, SUMI, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, "You %d · Computer %d" % [scores[0], scores[1]], f_bold, 22, SUMI, HORIZONTAL_ALIGNMENT_CENTER)
	var line := "You win the garden." if won else ("A tie. Play again to settle it." if scores[0] == scores[1] else "The computer wins this match. Play again for a rematch.")
	Look.label(v, line, f_ui, 18, SHEET_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	if won and milestone_text(matches_won) != "":
		Look.label(v, milestone_text(matches_won), f_display, 22, SUMI, HORIZONTAL_ALIGNMENT_CENTER)
	if records_text() != "":
		Look.label(v, records_text(), f_ui, 16, SUMI, HORIZONTAL_ALIGNMENT_CENTER)
	var again := _button(v, "Play again", restart, "ink", 20)
	again.custom_minimum_size.y = 56
	again.grab_focus()


func _open_menu() -> void:
	var v := _sheet(true)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, minf(get_viewport_rect().size.y * 0.7, 540.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	Look.label(inner, "Hanafuda Garden", f_display, 28, SUMI)
	Look.label(inner, HOW_TO, f_ui, 18, SUMI)
	Look.label(inner, "Sets", f_display, 22, SUMI)
	for entry in Guide.progress(captured[0]):
		var line := "%s · %d point%s — %s. You have %d of %d." % [entry["name"], entry["points"], "" if entry["points"] == 1 else "s", entry["detail"], entry["have"], entry["need"]]
		if entry["done"]:
			line += " Done."
		Look.label(inner, line, f_ui, 16, SUMI)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = reduced_motion
	rm.add_theme_font_override("font", f_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", SUMI)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, SUMI, RULE, WASHI)
	rm.toggled.connect(func(on: bool) -> void:
		reduced_motion = on
		motion.reduced_motion = on
		persist())
	inner.add_child(rm)
	Feedback.attach_toggles(self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inner.add_child(row)
	_button(row, "Restart match", restart, "paper", 17)
	_button(row, "Replay tips", _replay_tips, "paper", 17)
	if records_text() != "":
		Look.label(inner, records_text(), f_ui, 16, SHEET_MUTED)
	Look.label(inner, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", f_ui, 16, SHEET_MUTED)
	_button(v, "Close", _close_sheets, "ink")


func _replay_tips() -> void:
	_close_sheets()
	_set_coach(0)
	render()


# ── helpers ─────────────────────────────────────────────────────────────────
func _visible(nodes: Array) -> Array:
	return nodes.filter(func(n: Node) -> bool: return n.visible)


func _plant(c: int) -> String:
	return R.CARDS[c]["plant"]


func _short(c: int) -> String:
	return "%s, month %d" % [R.CARDS[c]["plant"], R.CARDS[c]["month"]]


func _pile(cards: Array) -> String:
	var n := {"Bright": 0, "Animal": 0, "Ribbon": 0, "Plain": 0}
	for c in cards:
		n[FlowerCard.category(R.CARDS[c]["kind"])] += 1
	return "Bright %d · Animal %d\nRibbon %d · Plain %d" % [n["Bright"], n["Animal"], n["Ribbon"], n["Plain"]]


# ── QA hooks (tools/qa_shot.gd) ─────────────────────────────────────────────
func qa_reset(seed_value: int) -> void:
	seed(seed_value)
	scores = [0, 0]
	round_index = 0
	coach_step = COACH.size()
	deal()


func qa_play_moves(n: int) -> void:
	for _k in n:
		if phase == "play" and not hands[0].is_empty():
			human_card(hands[0][0])
		elif phase == "match":
			choose_match(R.matches(pending, table)[0])
		elif phase == "decision":
			stop_now()
		else:
			return


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(7)
			qa_play_moves(2)
			if phase == "play" and not hands[0].is_empty():
				tap_hand(hands[0][0])
		"koikoi":
			qa_reset(11)
			for _k in 150:
				if phase == "decision":
					break
				if phase == "round_end":
					deal()
				else:
					qa_play_moves(1)
		"win":
			# Pick the first deterministic seed where the player takes the garden, so the shot shows a win.
			for seed_try in [3, 5, 8, 13, 21, 34]:
				qa_reset(seed_try)
				for _k in 800:
					if phase == "finished":
						break
					if phase == "round_end":
						deal()
					else:
						qa_play_moves(1)
				if scores[0] > scores[1]:
					break
		"menu":
			qa_reset(7)
			_open_menu()
