extends Control
## Mancala Shore: Kalah against three neighbours. Game flow, persistence and QA hooks.
## Rules: rules.gd. Computer: ai.gd. Board: board.gd. Sheets: sheets.gd. Tokens: palette.gd.
## Identity: tide teal, driftwood board, sea-glass stones. See ../DESIGN.md.
##
## The rules resolve at once. Playback only changes `shown`, the counts the board draws,
## and input stays closed (`busy`) until playback settles. Headless tests and reduced
## motion skip playback and the computer's pause, so they run synchronously.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const BoardView = preload("res://scripts/board.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const QA = preload("res://scripts/qa.gd")
const Narration = preload("res://scripts/narration.gd")
const HistoryStore = preload("res://scripts/history_store.gd")
const Recap = preload("res://scripts/recap.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Rises with every store build; the store's review request is made at most once per release.
const RELEASE := 13
## A finished game has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS := 2.5
const CPU_DELAY_S := 0.7
const STEP_S := 0.09
const SWEEP_CAPTURE := 6
const MAX_HISTORY := 40
const HINT_LEVEL := 2
const COACH_DONE := 3
const TEMPERAMENT := ["Gentle", "Steady", "Sharp"]
## Opponent index for Two players on one phone: no computer, two people share the board.
const TWO := 3

# ── state (persisted unless noted) ──────────────────────────────────────────
var board: Array = []
var turn := 0
var opponent := 0
var next_opponent := 0
var stones := 4
var next_stones := 4
var finished := false
var moves := 0
var preview_pref := -1
var coach_step := 0
var reduced_motion := false
var wins: Array = [0, 0, 0]
var losses: Array = [0, 0, 0]
var draws: Array = [0, 0, 0]
var margin: Array = [0, 0, 0]
var best_capture := 0
var extra_turns := 0
# not persisted
var shown: Array = []
var narration := ""
var history: Array = []
var busy := false
var confirm_new := false
var hint_pit := -1
var hint_path: Array = []
var _hint_board: Array = []
var _hint_pit := -1
var _hint_side := -1
var preview_pit := -1
var preview_path: Array = []
var hold_cpu := false
var force_fast := false
var ticket := 0
var rng := RandomNumberGenerator.new()
var play_tween: Tween
var last_result: Dictionary = {}
var last_side := 0
var last_cpu_from := -1
var last_cpu_to := -1
var capture_pits: Array = []

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var review := ReviewBridge.new()
var _review_rest := Timer.new()
var board_view: BoardView
var sheets: SheetsView
var page: VBoxContainer
var margin_box: MarginContainer
var scroll: ScrollContainer
var f_display: Font
var f_ui: Font
var f_ui_bold: Font
var f_count: Font
var opp_title: Label
var opp_sub: Label
var narration_label: Label
var title_label: Label
var help_button: Button
## The last hint's one-sentence reason, shown under "Why?" in the help sheet.
var hint_why := ""
var undo_btn: Button
var hint_btn: Button
var menu_btn: Button
var new_btn: Button
var coach_panel: PanelContainer
var you_caption: Label
var coach_label: Label
var fx_layer: Control
var sheet_layer: Control


func _ready() -> void:
	motion.owner = self
	rng.randomize()
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	Display.watch(self)
	render()
	# Before the computer's turn: a resumed game can be finished by its first move.
	review.load_state()
	_review_rest.one_shot = true
	_review_rest.wait_time = REVIEW_REST_SECONDS
	_review_rest.timeout.connect(_ask_for_review)
	add_child(_review_rest)
	if not finished and turn == 1 and not two_players():
		_schedule_cpu()
	else:
		busy = false
		render()


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 700)
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)
	f_count = Look.font(P.FONT_UI, 700, {}, {"tnum": 1})


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	if s.is_empty():
		_fresh_board()
		return
	stones = _pick(s.get("stones"), [3, 4], 4)
	next_stones = _pick(s.get("next_stones"), [3, 4], 4)
	opponent = _pick(s.get("opponent"), [0, 1, 2, TWO], 0)
	next_opponent = _pick(s.get("next_opponent"), [0, 1, 2, TWO], 0)
	preview_pref = _pick(s.get("preview"), [-1, 0, 1], -1)
	coach_step = _pick(s.get("coach"), [0, 1, 2, 3], 0)
	reduced_motion = s.get("reduced_motion", false) == true
	var rec: Variant = s.get("records")
	if rec is Dictionary:
		wins = _triple(rec.get("wins"))
		losses = _triple(rec.get("losses"))
		draws = _triple(rec.get("draws"))
		margin = _triple(rec.get("margin"))
	if not R.valid_board(s.get("board"), stones):
		_fresh_board()
		return
	board = _ints(s["board"])
	turn = _pick(s.get("turn"), [0, 1], 0)
	moves = _count(s.get("moves"), 0, 100000)
	best_capture = _count(s.get("best_capture"), 0, 100000)
	extra_turns = _count(s.get("extra_turns"), 0, 100000)
	finished = s.get("finished") == true and R.game_over(board)
	if not finished and R.game_over(board):
		finished = true
	if finished:
		board = R.finish(board)
		turn = 0
	history = [] if finished else HistoryStore.load_entries(s.get("history"), stones, moves, MAX_HISTORY)
	shown = board.duplicate()


func _fresh_board() -> void:
	board = R.start(stones)
	turn = 0
	moves = 0
	best_capture = 0
	extra_turns = 0
	finished = false
	shown = board.duplicate()


func _pick(v: Variant, allowed: Array, fallback: int) -> int:
	if (v is int or v is float) and v == int(v) and allowed.has(int(v)):
		return int(v)
	return fallback


func _count(v: Variant, lo: int, hi: int) -> int:
	if (v is int or v is float) and v == int(v):
		return clampi(int(v), lo, hi)
	return lo


func _triple(v: Variant) -> Array:
	var out: Array = [0, 0, 0]
	if v is Array and v.size() == 3:
		for i in 3:
			out[i] = _count(v[i], 0, 100000)
	return out


func _ints(v: Array) -> Array:
	var out: Array = []
	for x in v:
		out.append(int(x))
	return out


func persist() -> void:
	save_data({"board": board, "turn": turn, "opponent": opponent, "next_opponent": next_opponent,
		"stones": stones, "next_stones": next_stones, "finished": finished, "moves": moves, "history": history,
		"preview": preview_pref, "coach": coach_step, "reduced_motion": reduced_motion,
		"records": {"wins": wins, "losses": losses, "draws": draws, "margin": margin},
		"best_capture": best_capture, "extra_turns": extra_turns})


func save_data(v: Dictionary) -> bool:
	return SaveFile.write(v)


func read_data() -> Dictionary:
	return SaveFile.read()


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.TIDE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.BLACK, 0.06, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin_box = MarginContainer.new()
	margin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin_box.add_theme_constant_override("margin_" + side, 18)
	margin_box.add_theme_constant_override("margin_top", 10)
	margin_box.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin_box)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_box.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_opponent()
	board_view = BoardView.new()
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.setup(f_count, f_display, Look.grain(Color(0.25, 0.13, 0.05), 0.12, 128, 3))
	board_view.pit_pressed.connect(_on_pit)
	board_view.resized.connect(_update_caption)
	page.add_child(board_view)
	_build_you()
	_build_actions()
	narration_label = Look.label(page, "", f_ui_bold, 20, P.SHELL)
	narration_label.custom_minimum_size.y = 64
	_build_coach()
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
	title_label = Look.label(head, "Mancala Shore", f_display, 30, P.SHELL, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_label.accessibility_name = "Mancala Shore"
	help_button = btn(head, "?", open_help, "plain", false, 24)
	help_button.name = "HelpButton"
	help_button.accessibility_name = "Help"
	help_button.custom_minimum_size = Vector2(52, 52)
	help_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_btn = btn(head, "Menu", _open_menu, "plain", false, 18)
	menu_btn.custom_minimum_size = Vector2(96, 52)
	menu_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	# Larger text changes the buttons' minimum width; refit the title when it does.
	menu_btn.minimum_size_changed.connect(_fit_title)
	help_button.minimum_size_changed.connect(_fit_title)
	get_viewport().size_changed.connect(_fit_title)


## Shrinks the title (30 px down to 18 px) until it fits beside the Help and Menu buttons.
func _fit_title() -> void:
	if title_label == null or help_button == null:
		return
	var k: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var avail := get_viewport_rect().size.x - 36.0 - help_button.get_combined_minimum_size().x \
		- menu_btn.get_combined_minimum_size().x - 16.0 - 24.0
	var base := 30
	while base > 18 and f_display.get_string_size("Mancala Shore", HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(base * k))).x > avail:
		base -= 1
	title_label.set_meta(&"_display_px", base)
	title_label.add_theme_font_size_override("font_size", int(round(base * k)))


func _build_opponent() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.TIDE_DEEP, 16, P.TIDE_DEEP, 0, P.SHADOW, 6, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	page.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	opp_title = Look.label(v, "", f_display, 24, P.SHELL)
	opp_sub = Look.label(v, "", f_ui, 16, P.FOAM)


func _build_you() -> void:
	you_caption = Look.label(page, "Your pits are on the bottom", f_ui, 16, P.FOAM)
	you_caption.accessibility_name = "Your pits"


## Says where your pits are: the right column when the board stands in two columns.
func _update_caption() -> void:
	if board_view == null or you_caption == null:
		return
	if two_players():
		you_caption.text = "Game over" if finished else "Player %d's turn" % (turn + 1)
		return
	you_caption.text = "Your pits are on the right" if board_view.vertical else "Your pits are on the bottom"


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = btn(row, "Undo", _undo, "plain", false, 18)
	hint_btn = btn(row, "Hint", _hint, "plain", false, 18)
	new_btn = btn(row, "New game", _new_game_pressed, "plain", false, 18)


func _build_coach() -> void:
	coach_panel = PanelContainer.new()
	coach_panel.add_theme_stylebox_override("panel", Look.box(P.TIDE_DEEP, 16, P.FOAM, 1, P.SHADOW, 6, Vector2(0, 3), Vector4(14, 12, 14, 12)))
	page.add_child(coach_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	coach_panel.add_child(v)
	coach_label = Look.label(v, "", f_ui, 18, P.SHELL)
	var got := btn(v, "Got it", _got_it, "primary", true, 18)
	got.size_flags_horizontal = Control.SIZE_SHRINK_END


## A dressed button: "primary" is the sun key, "selected" marks a current choice.
func btn(parent: Node, text: String, cb: Callable, kind: String = "plain", selected: bool = false, px: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := P.TIDE_DEEP
	var ink := P.SHELL
	var edge := P.FOAM
	if kind == "primary":
		fill = P.SUN
		ink = P.BARK
		edge = P.DRIFTWOOD_EDGE
	elif selected:
		fill = P.FOAM
		ink = P.BARK
		edge = P.SHELL
	Look.dress(b, {
		"normal": Look.key(fill, 14, edge, 3),
		"hover": Look.key(fill.lightened(0.08), 14, edge, 3),
		"pressed": Look.key(fill.darkened(0.12), 14, edge, 1),
		"disabled": Look.box(Color("#2A5A5F"), 14, Color("#3E6E73"), 1),
		"focus": Look.focus_ring(P.SUN, 14),
		"ink": ink,
		"ink_disabled": Color("#B9D3CF"),
	}, f_ui_bold, px)
	b.pressed.connect(_on_btn.bind(b, cb))
	parent.add_child(b)
	return b


func _on_btn(b: Button, cb: Callable) -> void:
	motion.press(b)
	cb.call()


func render() -> void:
	if board_view == null:
		return
	var open := _open()
	board_view.set_preview(preview_pit, preview_path)
	board_view.set_hint(hint_pit, hint_path)
	board_view.set_state(shown, _mover_side(), open, _them_name(), _you_name())
	board_view.set_last_move(last_cpu_from, last_cpu_to)
	board_view.set_capture(capture_pits)
	_update_caption()
	_update_header()
	_fit_title()
	narration_label.text = narration
	undo_btn.disabled = not (open and not history.is_empty())
	hint_btn.disabled = not open
	new_btn.text = "Confirm" if confirm_new else "New game"
	coach_panel.visible = coach_step < COACH_DONE
	coach_label.text = P.COACH[coach_step] if coach_step < COACH_DONE else ""


## Two players share the phone: no computer, and whoever is to move may play.
func two_players() -> bool:
	return opponent == TWO


## "Player 1" or "Player 2" in two-player mode; otherwise "You" or the neighbour's name.
func side_name(side: int) -> String:
	if two_players():
		return "Player %d" % (side + 1)
	return "You" if side == 0 else AI.NAMES[opponent]


## The side whose pits the board lets you press: the side to move in two-player mode.
func _mover_side() -> int:
	return turn if two_players() else 0


func _you_name() -> String:
	return "Player 1's" if two_players() else "Your"


func _them_name() -> String:
	return "Player 2" if two_players() else AI.NAMES[opponent]


func _update_header() -> void:
	if two_players():
		opp_title.text = "Two players"
		opp_sub.text = "Player 1 right · Player 2 left" if board_view.vertical else "Player 1 bottom · Player 2 top"
		return
	opp_title.text = AI.NAMES[opponent]
	opp_sub.text = "%s · You %d–%d · %d draws" % [TEMPERAMENT[opponent], int(wins[opponent]), int(losses[opponent]), int(draws[opponent])]


func _open() -> bool:
	return not busy and not finished and (turn == 0 or two_players())


# ── input ───────────────────────────────────────────────────────────────────
func _on_pit(p: int) -> void:
	if not _open() or not R.legal(board, turn).has(p):
		return
	motion.press(board_view.pit_button(p))
	Feedback.play("tap", self)
	hint_pit = -1
	hint_path = []
	confirm_new = false
	_clear_marks()
	if _landing_preview_on():
		if preview_pit == p:
			_commit(p)
			return
		preview_pit = p
		var r: Dictionary = R.sow(board, turn, p)
		preview_path = r["path"]
		narration = _landing_text(r).trim_suffix(" Tap again to sow.")
		render()
		return
	_commit(p)


## Forgets where the computer last lifted and sowed, and any capture rings.
func _clear_marks() -> void:
	last_cpu_from = -1
	last_cpu_to = -1
	capture_pits = []


## The two pits of a capture: the landing pit and the one opposite. Empty if none.
func _capture_pits_of(r: Dictionary) -> Array:
	if int(r["captured"]) <= 0:
		return []
	var last := int(r["last"])
	return [last, 12 - last]


func _landing_text(r: Dictionary) -> String:
	if two_players():
		return Narration.landing_text_side(r, turn, side_name(turn), side_name(1 - turn))
	return Narration.landing_text(r, AI.NAMES[opponent])


func _commit(p: int) -> void:
	var side := turn
	preview_pit = -1
	preview_path = []
	hint_pit = -1
	hint_path = []
	history.append({"board": board.duplicate(), "moves": moves, "best_capture": best_capture, "extra_turns": extra_turns, "turn": side})
	if history.size() > MAX_HISTORY:
		history.pop_front()
	var before: Array = board.duplicate()
	var r: Dictionary = R.sow(board, side, p)
	board = r["board"]
	capture_pits = _capture_pits_of(r)
	moves += 1
	best_capture = maxi(best_capture, int(r["captured"]))
	extra_turns += 1 if bool(r["extra_turn"]) else 0
	turn = side if bool(r["extra_turn"]) else 1 - side
	if two_players():
		last_cpu_from = p
		last_cpu_to = int(r["last"])
	_teach(r)
	narration = _narrate_move(r, p, side)
	Feedback.play("chime" if int(r["captured"]) > 0 else "place", self)
	_play(r, before, side, p)


func _got_it() -> void:
	coach_step = COACH_DONE
	persist()
	render()


func _undo() -> void:
	if not _open() or history.is_empty():
		return
	var h: Dictionary = history.pop_back()
	board = _ints(h["board"])
	moves = int(h["moves"])
	best_capture = int(h.get("best_capture", best_capture))
	extra_turns = int(h.get("extra_turns", extra_turns))
	turn = int(h.get("turn", 0)) if two_players() else 0
	shown = board.duplicate()
	_clear_marks()
	preview_pit = -1
	preview_path = []
	hint_pit = -1
	hint_path = []
	confirm_new = false
	if two_players():
		narration = "Took back %s's move." % side_name(turn)
	else:
		narration = "Took back your move and %s's reply." % AI.NAMES[opponent]
	persist()
	render()


func _hint() -> void:
	if not _open():
		return
	confirm_new = false
	var side := turn
	# Hint does not change the board, so repeat presses on one position reuse the search.
	if board != _hint_board or side != _hint_side:
		_hint_board = board.duplicate()
		_hint_side = side
		_hint_pit = int(AI.choose(board, side, HINT_LEVEL, null, not _fast())["pit"])
	hint_pit = _hint_pit
	hint_path = R.sow(board, side, hint_pit)["path"]
	preview_pit = -1
	preview_path = []
	hint_why = hint_reason(board, hint_pit, side)
	narration = "Try pit %d." % Narration.pit_number(hint_pit, side)
	render()


## One calm sentence on why the hinted pit is good. Pure: reads board and pit only.
func hint_reason(b: Array, pit: int, side: int = 0) -> String:
	if two_players():
		return Narration.hint_reason_side(b, pit, side, side_name(side), side_name(1 - side))
	return Narration.hint_reason(b, pit, AI.NAMES[opponent])


func _new_game_pressed() -> void:
	if busy:
		return
	if _in_progress() and not confirm_new:
		confirm_new = true
		narration = "Start over? This game will not count."
		render()
		return
	_start_game()


func request_new_game() -> void:
	sheets.close_all()
	_new_game_pressed()


func play_again() -> void:
	sheets.close_all()
	_start_game()


func play_next(i: int) -> void:
	next_opponent = i
	sheets.close_all()
	_start_game()


func _in_progress() -> bool:
	return moves > 0 and not finished


func _start_game() -> void:
	opponent = next_opponent
	stones = next_stones
	ticket += 1
	if play_tween != null and play_tween.is_valid():
		play_tween.kill()
	_fresh_board()
	busy = false
	confirm_new = false
	history.clear()
	_clear_marks()
	preview_pit = -1
	preview_path = []
	hint_pit = -1
	hint_path = []
	narration = _opening_text()
	persist()
	render()


# ── teaching and narration ──────────────────────────────────────────────────
func _teach(r: Dictionary) -> void:
	if coach_step == 0:
		coach_step = 1
	if bool(r["extra_turn"]) and coach_step < 2:
		coach_step = 2
	if int(r["captured"]) > 0:
		coach_step = COACH_DONE


func _narrate_you(r: Dictionary, p: int) -> String:
	return Narration.narrate_you(r, p, AI.NAMES[opponent])


## The line for a move by `side`: the mover's name in two-player mode, else the neighbour wording.
func _narrate_move(r: Dictionary, p: int, side: int) -> String:
	if two_players():
		return Narration.narrate_side(r, p, side_name(side), side_name(1 - side), side)
	return _narrate_you(r, p)


func _narrate_them(r: Dictionary, p: int) -> String:
	return Narration.narrate_them(r, p, AI.NAMES[opponent])


# ── playback and the computer's turn ────────────────────────────────────────
func _fast() -> bool:
	return force_fast or DisplayServer.get_name() == "headless" or motion.reduced_motion


## Plays one sow stone by stone (or applies it at once when fast), then settles.
func _play(r: Dictionary, before: Array, side: int, pit: int) -> void:
	busy = true
	last_result = r
	last_side = side
	if _fast():
		shown = board.duplicate()
		_settle()
		return
	shown = before.duplicate()
	var tw := create_tween()
	play_tween = tw
	tw.tween_callback(_lift.bind(pit))
	for p in r["path"]:
		tw.tween_interval(STEP_S)
		tw.tween_callback(_drop.bind(int(p)))
	tw.tween_interval(STEP_S)
	tw.tween_callback(_settle)


func _lift(pit: int) -> void:
	shown[pit] = 0
	board_view.set_shown(shown)


func _drop(p: int) -> void:
	shown[p] = int(shown[p]) + 1
	var btn_p := board_view.pit_button(p)
	if btn_p != null:
		motion.pop(btn_p)
	board_view.set_shown(shown)


func _settle() -> void:
	shown = board.duplicate()
	busy = false
	_signal_result()
	_advance()


## Store moments: a six-stone capture sweeps the captured pits into the store, and an
## extra turn makes that store glow briefly.
func _signal_result() -> void:
	if _fast() or last_result.is_empty():
		return
	var store: Control = board_view.store_node(6 if last_side == 0 else 13)
	if int(last_result["captured"]) >= SWEEP_CAPTURE:
		motion.sweep([store], P.SUN)
	elif bool(last_result["extra_turn"]) or int(last_result["captured"]) > 0:
		motion.pulse(store)


func _advance() -> void:
	if R.game_over(board):
		_finish_game()
		return
	persist()
	render()
	if turn == 1 and not two_players():
		_schedule_cpu()


func _opening_text() -> String:
	if not two_players():
		return "Your turn."
	return "Player 1 starts."


func _schedule_cpu() -> void:
	busy = true
	ticket += 1
	if hold_cpu:
		busy = false
		return
	if _fast():
		_cpu_move(ticket)
		return
	get_tree().create_timer(CPU_DELAY_S).timeout.connect(_cpu_move.bind(ticket), CONNECT_ONE_SHOT)


func _cpu_move(t: int) -> void:
	if t != ticket or finished or turn != 1:
		return
	var c: Dictionary = AI.choose(board, 1, opponent, rng, not _fast())
	var pit := int(c["pit"])
	if pit < 0:
		return
	var before: Array = board.duplicate()
	var r: Dictionary = R.sow(board, 1, pit)
	board = r["board"]
	# Keep your capture rings through the reply unless the computer captures too.
	if int(r["captured"]) > 0:
		capture_pits = _capture_pits_of(r)
	last_cpu_from = pit
	last_cpu_to = int(r["last"])
	moves += 1
	turn = 1 if bool(r["extra_turn"]) else 0
	narration = _narrate_them(r, pit)
	_play(r, before, 1, pit)


func _finish_game() -> void:
	if finished:
		return
	board = R.finish(board)
	shown = board.duplicate()
	finished = true
	turn = 0
	busy = false
	hint_pit = -1
	hint_path = []
	history.clear()
	var w := R.winner(board)
	var mine := R.score_of(board, 0)
	var theirs := R.score_of(board, 1)
	# Two-player games do not touch the neighbour records.
	if not two_players():
		_record(w)
	var card := _result_card(w, mine, theirs)
	if w == 0 or (w == 1 and two_players()):
		Feedback.play("solve", self)
		_celebrate()
	persist()
	render()
	if two_players():
		sheets.open_result(card[0], card[1])
	else:
		sheets.open_result(card[0], card[1], Recap.recap_line(best_capture, extra_turns), Recap.next_neighbour(opponent, w))
	_round_finished()


## Every finished game counts, won, lost or drawn, against a neighbour or by two players.
## Only counts and days are kept, on the device.
func _round_finished() -> void:
	review.record_completion(review.completions() + 1)
	_review_rest.start()


## A tap or key means the player is busy; the request then waits for the next finished game.
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_review_rest.stop()


## The store's own review prompt, only at a pause over a finished game (foundry/review_gate.gd):
## the result card or the bare board is on screen, never the Menu or Help.
func _ask_for_review() -> void:
	if not finished or busy:
		return
	if sheet_layer.get_child_count() > 0 and not sheets.showing_result:
		return
	review.maybe_request_review(RELEASE, true)


## Title and body for the result card, and the closing narration line.
func _result_card(w: int, mine: int, theirs: int) -> Array:
	if two_players():
		return _two_result(w, mine, theirs)
	var name: String = AI.NAMES[opponent]
	if w == 0:
		narration = "The board is clear. You won %d to %d." % [mine, theirs]
		return ["You won", "%d to %d against %s." % [mine, theirs, name]]
	if w == 1:
		narration = "The board is clear. %s won %d to %d." % [name, theirs, mine]
		return ["%s took the shore" % name, "%s won %d to %d. Play again for a rematch." % [name, theirs, mine]]
	narration = "The board is clear. A draw, %d each." % mine
	return ["A draw", "%d each against %s." % [mine, name]]


func _two_result(w: int, mine: int, theirs: int) -> Array:
	if w < 0:
		narration = "The board is clear. A draw, %d each." % mine
		return ["A draw", "%d each." % mine]
	var won := mine if w == 0 else theirs
	var lost := theirs if w == 0 else mine
	narration = "The board is clear. %s won %d to %d." % [side_name(w), won, lost]
	return ["%s wins" % side_name(w), "%d to %d." % [won, lost]]


func _record(w: int) -> void:
	var o := opponent
	if w == 0:
		wins[o] = int(wins[o]) + 1
		margin[o] = maxi(int(margin[o]), R.score_of(board, 0) - R.score_of(board, 1))
	elif w == 1:
		losses[o] = int(losses[o]) + 1
	else:
		draws[o] = int(draws[o]) + 1


func _celebrate() -> void:
	if _fast():
		return
	var cells: Array = []
	for p in [0, 1, 2, 3, 4, 5, 7, 8, 9, 10, 11, 12]:
		cells.append(board_view.pit_button(p))
	motion.sweep(cells, P.SUN)
	var center := board_view.get_global_rect().get_center() - get_global_rect().position
	motion.celebrate(fx_layer, center, [P.SUN, P.FOAM, P.SHELL])


# ── sheets and settings ─────────────────────────────────────────────────────
func _open_menu(animate: bool = true) -> void:
	sheets.open_menu(animate)


## Opens the "?" help sheet; closing it puts focus back on the "?" button.
func open_help() -> void:
	sheets.open_help(help_button)


## The sentence under "Why?": the last hint's reason, or "" before any hint on this board.
func why_text() -> String:
	return hint_why if hint_pit >= 0 else ""


func _close_sheets() -> void:
	sheets.close_all()


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


func set_landing_preview(on: bool) -> void:
	preview_pref = 1 if on else 0
	preview_pit = -1
	preview_path = []
	persist()
	render()


func landing_preview_on() -> bool:
	return _landing_preview_on()


func _landing_preview_on() -> bool:
	if preview_pref >= 0:
		return preview_pref == 1
	return _games_done() == 0


func _games_done() -> int:
	var total := 0
	for i in 3:
		total += int(wins[i]) + int(losses[i]) + int(draws[i])
	return total


func choose_opponent(i: int) -> void:
	next_opponent = i
	persist()
	sheets.open_menu(false)


func choose_stones(n: int) -> void:
	next_stones = n
	persist()
	sheets.open_menu(false)


func replay_tips() -> void:
	coach_step = 0
	sheets.close_all()
	persist()
	render()


func record_line(i: int) -> String:
	return Recap.record_line(AI.NAMES[i], int(wins[i]), int(losses[i]), int(draws[i]), int(margin[i]))


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	QA.new(self).reset(seed_value)


func qa_play_moves(n: int) -> void:
	QA.new(self).play_moves(n)


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	QA.new(self).mode(mode)
