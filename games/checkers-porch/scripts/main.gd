extends Control
## Checkers Porch: presentation and flow. Rules: rules.gd. Computer neighbours: ai.gd.
## Board view: board.gd. Sheets (Menu, result, confirm): sheets.gd. Tokens and copy:
## palette.gd. Identity and motion: ../DESIGN.md.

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
const Save = preload("res://scripts/save.gd")
const PlaqueView = preload("res://scripts/plaque.gd")
const HintReason = preload("res://scripts/hint_reason.gd")
const Ledger = preload("res://scripts/ledger.gd")

const AI_DELAY := 0.5
const COMPACT_HEIGHT := 740.0
const BOARD_MAX := 560.0
const SIDE_MARGIN := 8.0
## Header width that is not title: 14 px pads each side, "?" 52, Menu 96, two 8 px gaps, slack 4.
const HEADER_RESERVED := 14.0 * 2.0 + 52.0 + 96.0 + 8.0 * 2.0 + 4.0
const WORDS := ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]

# ── state (persisted; the game itself lives in `history`'s last entry) ──────
var board: Array = R.start()
var to_move: int = R.DARK
var history: Array = []
var opponent := 0
var next_opponent := 0
var two_player := false
var next_two_player := false
var jumps_required := true
var show_risk := false
var over := false
var result := ""
var moves_made := 0
var kings_made := 0
var taken_by_you := 0
var taken_by_them := 0
var wins: Array = [0, 0, 0]
var losses: Array = [0, 0, 0]
var draws: Array = [0, 0, 0]
var fewest: Array = [0, 0, 0]
var best_kings := 0
var coach_step := 0
var reduced_motion := false
var last_path: Array = []
# ── not persisted ───────────────────────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var selected := -1
var prefix: Array = []
var legal: Array = []
var ai_wait := false
var ai_token := 0
var hint_path: Array = []
## The last hint's one-sentence reason, shown under "Why?" in the help sheet.
var last_hint_why := ""
var taken_marks: Array = []
var note := ""
var qa_hold := false
var motion := Motion.new()
var f_display: Font
var f_ui: Font
var f_ui_bold: Font
var scroll: ScrollContainer
var margin_box: MarginContainer
var page: VBoxContainer
var board_view: BoardView
var sheets: SheetsView
var fx_layer: Control
var sheet_layer: Control
var opp_plaque: PlaqueView
var you_plaque: PlaqueView
var coach_box: PanelContainer
var spacer_a: Control
var spacer_b: Control
var compact := false
var coach_label: Label
var status_label: Label
var title_label: Label
var title_room := 0.0
var undo_btn: Button
var hint_btn: Button


func _ready() -> void:
	motion.owner = self
	rng.randomize()
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	render()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if to_move == R.LIGHT and not over and not two_player:
		_schedule_ai()


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 700, {}, {"lnum": 1})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)


# ── persistence ─────────────────────────────────────────────────────────────
## Loads settings, records and the game. Any field that fails validation falls back to
## its default, and a game that fails validation starts fresh; nothing here can crash.
func _load() -> void:
	var s := Save.read()
	if s.is_empty():
		history = Save.fresh_history(board, to_move)
		return
	opponent = Save.int_in(s.get("opponent"), 0, 2, 0)
	next_opponent = Save.int_in(s.get("next_opponent"), 0, 2, 0)
	if s.get("two") is bool:
		two_player = s["two"]
	if s.get("next_two") is bool:
		next_two_player = s["next_two"]
	if s.get("jumps") is bool:
		jumps_required = s["jumps"]
	if s.get("show_risk") is bool:
		show_risk = s["show_risk"]
	coach_step = Save.int_in(s.get("coach"), 0, P.COACH.size(), 0)
	reduced_motion = s.get("reduced_motion") == true
	wins = Save.triple(s.get("wins"))
	losses = Save.triple(s.get("losses"))
	draws = Save.triple(s.get("draws"))
	fewest = Save.triple(s.get("fewest"))
	best_kings = Save.int_in(s.get("best_kings"), 0, 12, 0)
	last_path = Save.valid_path(s.get("last_path"))
	history = Save.valid_history(s.get("history"))
	if history.is_empty():
		history = Save.fresh_history(board, to_move)
		return
	var last: Dictionary = history[history.size() - 1]
	board = last["board"]
	to_move = last["side"]
	var st: Array = last["stats"]
	moves_made = st[0]
	kings_made = st[1]
	taken_by_you = st[2]
	taken_by_them = st[3]
	_refresh_over()


func _refresh_over() -> void:
	over = false
	result = ""
	var w := R.winner(board, to_move, jumps_required)
	if w != 0:
		over = true
		result = _outcome(w)
	elif R.is_draw(history):
		over = true
		result = "draw"


func persist() -> void:
	var trimmed: Array = history.slice(maxi(0, history.size() - Save.SAVE_HISTORY))
	Save.write({"history": trimmed, "opponent": opponent, "next_opponent": next_opponent,
		"two": two_player, "next_two": next_two_player, "jumps": jumps_required, "show_risk": show_risk, "last_path": last_path, "coach": coach_step,
		"reduced_motion": reduced_motion, "wins": wins, "losses": losses, "draws": draws,
		"fewest": fewest, "best_kings": best_kings})


## The saved state (validated by _load when a game starts).
func read_data() -> Dictionary:
	return Save.read()


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.HAINT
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
	margin_box.add_theme_constant_override("margin_top", 10)
	margin_box.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin_box)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_box.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	opp_plaque = _plaque()
	coach_box = _build_coach()
	spacer_a = _spacer()
	board_view = BoardView.new()
	board_view.build()
	board_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board_view.square_pressed.connect(tap_square)
	page.add_child(board_view)
	you_plaque = _plaque()
	spacer_b = _spacer()
	_build_status()
	_build_actions()
	fx_layer = _layer()
	sheet_layer = _layer()
	sheets = SheetsView.new(self)
	sheets.sheet_layer = sheet_layer


## Flexible space: two equal spacers share the spare height on tall phones, so the board
## floats mid-screen and the status line and keys sit lower, near the thumbs.
func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(c)
	return c


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


## Board sits 8 px from each edge (cells must stay >= 44 px at 375 wide); the board is
## capped at BOARD_MAX and centred on wide screens.
func _layout() -> void:
	var vw := get_viewport_rect().size.x
	var m := maxf(SIDE_MARGIN, (vw - BOARD_MAX) / 2.0)
	margin_box.add_theme_constant_override("margin_left", int(m))
	margin_box.add_theme_constant_override("margin_right", int(m))
	# The scroll container reserves the vertical scrollbar's width inside its minimum size,
	# so the board gives that width back or the page overflows the right edge by it.
	var bar := scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var side := floorf(vw - 2.0 * m - bar)
	board_view.fit(side)
	# Short screens (canvas height under 740) collapse each plaque to one line and tighten
	# the spacing, so the keys stay on screen without scrolling.
	compact = get_viewport_rect().size.y < COMPACT_HEIGHT
	# Narrow phones shrink the title until it fits on one line beside the "?" and Menu buttons.
	_fit_title(vw - 2.0 * m - bar - HEADER_RESERVED)
	page.add_theme_constant_override("separation", 8 if compact else 10)
	margin_box.add_theme_constant_override("margin_top", 6 if compact else 10)
	render()


## Fits the title on one line in `room`: the largest base size from 30 down to 18 whose
## displayed size (x1.25 with Larger text) fits. The base is stored where display.gd reads
## it, so toggling Larger text scales from the fitted size; render() refits after a toggle.
func _fit_title(room: float) -> void:
	title_room = room
	var k: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var base := 30
	while base > 18 and f_display.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(base * k))).x > room:
		base -= 1
	title_label.set_meta(&"_display_px", base)
	title_label.add_theme_font_size_override("font_size", int(round(base * k)))


func _pad(node: Control, px: int = 14) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", px)
	m.add_theme_constant_override("margin_right", px)
	m.add_child(node)
	page.add_child(m)
	return m


func _build_header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_pad(head)
	title_label = Look.label(head, "Checkers Porch", f_display, 30, P.IVORY, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_build_help_button(head)
	var menu_b := SheetsView.make_button(head, "Menu", open_menu.bind(true), false, Vector2(96, 52), f_ui_bold)
	menu_b.size_flags_horizontal = Control.SIZE_SHRINK_END


## The round "?" button between the title and Menu. Same place on every screen.
func _build_help_button(parent: Node) -> void:
	var b := Button.new()
	b.name = "HelpButton"
	b.text = "?"
	b.accessibility_name = "Help"
	b.custom_minimum_size = Vector2(52, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var states := {"normal": Look.key(P.HAINT_DEEP, 26, P.EDGE, 2),
		"hover": Look.key(Color("#2F4C5F"), 26, P.EDGE, 2),
		"pressed": Look.key(Color("#1B2C39"), 26, P.EDGE, 1),
		"disabled": Look.box(P.HAINT, 26, P.EDGE, 1),
		"focus": Look.focus_ring(P.LANTERN, 26), "ink": P.IVORY, "ink_disabled": Color("#9FB0BA")}
	Look.dress(b, states, f_ui_bold, 22)
	b.pressed.connect(open_help)
	parent.add_child(b)


func _plaque() -> PlaqueView:
	var p := PlaqueView.new()
	p.build(page, f_display, f_ui, f_ui_bold)
	return p


func _build_coach() -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(P.HAINT_DEEP, 16, P.LANTERN, 2, P.SHADOW, 8, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	page.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	coach_label = Look.label(v, "", f_ui, 17, P.IVORY)
	SheetsView.make_button(v, "Got it", _got_it, true, Vector2(0, 48), f_ui_bold)
	return box


func _build_status() -> void:
	status_label = Look.label(null, "", f_ui_bold, 18, P.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_pad(status_label, 14)


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = SheetsView.make_button(row, "Undo", undo, false, Vector2(0, 52), f_ui_bold)
	hint_btn = SheetsView.make_button(row, "Hint", hint, false, Vector2(0, 52), f_ui_bold)
	SheetsView.make_button(row, "New game", _on_new_game, false, Vector2(0, 52), f_ui_bold)


# ── rules state helpers ─────────────────────────────────────────────────────
func _can_play() -> bool:
	return not over and not ai_wait and (to_move == R.DARK or two_player)


func _can_undo() -> bool:
	if two_player:
		return not over and history.size() >= 2
	return _can_play() and history.size() >= 2


func _refresh_legal() -> void:
	legal = R.legal_moves(board, to_move, jumps_required) if (not over and (to_move == R.DARK or two_player)) else []


func side_name(side: int) -> String:
	return "Dark" if side == R.DARK else "Light"


## The result key for side `w` winning: "dark"/"light" in two-player mode, else "win"/"loss".
func _outcome(w: int) -> String:
	if two_player:
		return "dark" if w == R.DARK else "light"
	return "win" if w == R.DARK else "loss"


func _clear_selection() -> void:
	selected = -1
	prefix = []


static func _starts_with(path: Array, pre: Array) -> bool:
	for k in pre.size():
		if path[k] != pre[k]:
			return false
	return true


## Squares the selected piece can move to next (continuing its current path).
func _dests() -> Array:
	var out: Array = []
	if selected < 0:
		return out
	for m in legal:
		var p: Array = m["path"]
		if p.size() > prefix.size() and _starts_with(p, prefix) and not out.has(p[prefix.size()]):
			out.append(p[prefix.size()])
	return out


func _exact(p: Array) -> Dictionary:
	for m in legal:
		if m["path"] == p:
			return m
	return {}


func _jumps_available() -> bool:
	return jumps_required and not R.jumper_squares(legal).is_empty()


# ── taps ────────────────────────────────────────────────────────────────────
## One dark square tapped: select a piece, move the selected piece, or refuse with a reason.
func tap_square(i: int) -> void:
	taken_marks = []
	note = ""
	hint_path = []
	if over:
		render()
		return
	if not _can_play():
		note = P.THINKING % P.name_of(opponent) if ai_wait else P.YOUR_MOVE
		render()
		return
	motion.press(board_view.button(i))
	_refresh_legal()
	if selected >= 0 and _dests().has(i):
		_step(i)
		return
	var v: int = board[i]
	if v * to_move > 0:
		if i == selected:
			_clear_selection()
			render()
		else:
			_select(i)
		return
	if selected >= 0:
		_clear_selection()
		render()
		return
	if v * to_move < 0:
		if two_player:
			_refuse("It is %s's turn." % side_name(to_move), i)
		else:
			_refuse("That is %s's piece." % P.name_of(opponent), i)
	elif two_player:
		_refuse("Tap one of %s's pieces." % side_name(to_move), i)
	else:
		_refuse("Tap one of your dark pieces.", i)


func _select(i: int) -> void:
	if not R.from_squares(legal).has(i):
		_refuse(P.JUMP_REQUIRED if _jumps_available() else P.NO_MOVE, i)
		return
	selected = i
	prefix = [i]
	if coach_step == 0 and to_move == R.DARK:
		coach_step = 1
		persist()
	render()


## Moves the selected piece to `d`. A complete move plays at once; a multi-jump with one
## way on continues by itself until the sequence is complete.
func _step(d: int) -> void:
	var nxt: Array = prefix + [d]
	var exact := _exact(nxt)
	if not exact.is_empty():
		_play(exact, true)
		return
	prefix = nxt
	var ds := _dests()
	while ds.size() == 1:
		prefix = prefix + [ds[0]]
		exact = _exact(prefix)
		if not exact.is_empty():
			_play(exact, true)
			return
		ds = _dests()
	render()


func _refuse(text: String, i: int) -> void:
	note = text
	motion.shake(board_view.button(i))
	if text == P.JUMP_REQUIRED:
		for j in R.jumper_squares(legal):
			motion.pulse(board_view.button(j))
		if coach_step == 2 and to_move == R.DARK:
			coach_step = 3
			persist()
	render()


# ── turns ───────────────────────────────────────────────────────────────────
func _play(mv: Dictionary, by_player: bool) -> void:
	var prev: Array = board
	var path: Array = mv["path"]
	var caps: Array = mv["captures"]
	var mover := to_move
	history = R.record(history, board, mv)
	board = R.apply(board, mv)
	to_move = -mover
	last_path = path
	if by_player or two_player:
		taken_marks = []
	else:
		taken_marks = caps.duplicate()
	_clear_selection()
	# Stats follow the mover: Dark's moves and captures are yours, Light's are theirs.
	if mover == R.DARK:
		moves_made += 1
		taken_by_you += caps.size()
		if mv["crowns"]:
			kings_made += 1
		if coach_step == 1:
			coach_step = 2
		if not caps.is_empty() and coach_step == 2:
			coach_step = 3
	else:
		taken_by_them += caps.size()
	history[history.size() - 1]["stats"] = [moves_made, kings_made, taken_by_you, taken_by_them]
	note = _move_note(mover, by_player, caps.size(), mv["crowns"])
	if _check_end():
		return
	render()
	if not (motion.reduced_motion or DisplayServer.get_name() == "headless"):
		board_view.slide(path, prev, caps)
	if (by_player or two_player) and mv["crowns"]:
		_crown_moment(path[path.size() - 1])
	else:
		motion.pop(board_view.button(path[path.size() - 1]))
	persist()
	_schedule_ai()


func _move_note(mover: int, by_player: bool, taken: int, crowns: bool) -> String:
	if two_player:
		if crowns:
			return "%s crowned a king." % side_name(mover)
		return "%s took %s." % [side_name(mover), WORDS[mini(taken, 12)]] if taken > 0 else ""
	if by_player:
		if crowns:
			return "Crowned. Your king is free."
		return "You took %s." % WORDS[mini(taken, 12)] if taken > 0 else ""
	if crowns:
		return "%s crowned a king." % P.name_of(opponent)
	return "%s took %s." % [P.name_of(opponent), WORDS[mini(taken, 12)]] if taken > 0 else ""


## Ends the game if the side to move has no legal move or the position is drawn.
func _check_end() -> bool:
	var w := R.winner(board, to_move, jumps_required)
	if w != 0:
		_finish(_outcome(w))
		return true
	if R.is_draw(history):
		_finish("draw")
		return true
	return false


func _finish(res: String) -> void:
	over = true
	result = res
	ai_wait = false
	ai_token += 1
	_clear_selection()
	if two_player:
		# Two players on one phone: no records, no ledger, no computer opponent.
		persist()
		render()
		if res != "draw":
			_ceremony()
		sheets.show_two_result(res, history.size() - 1)
		return
	var i := opponent
	var before: Array = Ledger.earned(wins, best_kings)
	if res == "win":
		wins[i] += 1
		if fewest[i] == 0 or moves_made < fewest[i]:
			fewest[i] = moves_made
		best_kings = maxi(best_kings, kings_made)
	elif res == "loss":
		losses[i] += 1
	else:
		draws[i] += 1
	var fresh: Array = Ledger.newly(before, Ledger.earned(wins, best_kings))
	persist()
	render()
	if res == "win":
		_ceremony()
	sheets.show_result(res, moves_made, kings_made, P.name_of(opponent), fresh, Ledger.next_neighbour(res, i))


func _schedule_ai() -> void:
	if qa_hold or over or two_player or to_move != R.LIGHT:
		render()
		return
	ai_wait = true
	ai_token += 1
	var tok := ai_token
	render()
	var delay := 0.0 if DisplayServer.get_name() == "headless" else AI_DELAY
	get_tree().create_timer(delay).timeout.connect(_on_ai_timer.bind(tok))


func _on_ai_timer(tok: int) -> void:
	if tok != ai_token or over:
		return
	_ai_reply()


## The computer's move is chosen now (ai.gd, within budget) and applied at once; the board
## then slides the piece so the state never waits on motion.
func _ai_reply() -> void:
	ai_wait = false
	if over or to_move != R.LIGHT:
		render()
		return
	var pick: Dictionary = AI.choose(board, R.LIGHT, jumps_required, opponent, rng)
	var mv: Dictionary = pick["move"]
	if mv.is_empty():
		_finish("win")
		return
	_play(mv, false)


func _crown_moment(i: int) -> void:
	Feedback.play("chime", fx_layer)
	motion.celebrate(fx_layer, board_view.centre_global(i), [P.LANTERN, P.BRASS, P.IVORY])


func _ceremony() -> void:
	motion.sweep(board_view.buttons, P.LANTERN)
	motion.celebrate(fx_layer, board_view.get_global_rect().get_center(), [P.LANTERN, P.BRASS, P.IVORY])


# ── buttons ─────────────────────────────────────────────────────────────────
func undo() -> void:
	taken_marks = []
	note = ""
	if not _can_undo():
		render()
		return
	history.pop_back()
	# Two players: one move goes back, so the turn returns to whoever made it.
	while not two_player and history.size() > 1 and history[history.size() - 1]["side"] != R.DARK:
		history.pop_back()
	var e: Dictionary = history[history.size() - 1]
	board = e["board"]
	to_move = e["side"]
	var st: Array = e["stats"]
	moves_made = st[0]
	kings_made = st[1]
	taken_by_you = st[2]
	taken_by_them = st[3]
	last_path = []
	hint_path = []
	_clear_selection()
	persist()
	render()


func hint() -> void:
	note = ""
	hint_path = []
	if not _can_play():
		render()
		return
	var pick: Dictionary = AI.choose(board, to_move, jumps_required, 2, rng)
	var mv: Dictionary = pick["move"]
	if not mv.is_empty():
		# The arrow on the board is the hint; the reason waits behind "?" > Why?.
		hint_path = mv["path"]
		if two_player:
			note = "Hint for %s is shown." % side_name(to_move)
			last_hint_why = HintReason.reason(board, mv, to_move, jumps_required, "the search")
		else:
			note = "Hint: %s's move is shown." % P.name_of(2)
			last_hint_why = HintReason.reason(board, mv, R.DARK, jumps_required)
	_clear_selection()
	render()


## Opens the "?" help sheet. The control that has focus now is remembered, so closing the
## sheet puts focus back where it was.
func open_help() -> void:
	sheets.show_help(last_hint_why, get_viewport().gui_get_focus_owner())


func close_help() -> void:
	sheets.close_all()


func _got_it() -> void:
	coach_step = P.COACH.size()
	persist()
	render()


func _on_new_game() -> void:
	if over:
		new_game_confirmed()
	else:
		sheets.confirm_new_game()


func new_game_confirmed() -> void:
	new_game()
	sheets.close_all()


func new_game() -> void:
	taken_marks = []
	opponent = next_opponent
	two_player = next_two_player
	board = R.start()
	to_move = R.DARK
	history = Save.fresh_history(board, to_move)
	over = false
	result = ""
	moves_made = 0
	kings_made = 0
	taken_by_you = 0
	taken_by_them = 0
	last_path = []
	hint_path = []
	last_hint_why = ""
	ai_wait = false
	ai_token += 1
	note = ""
	_clear_selection()
	persist()
	render()


func open_menu(animate: bool = true) -> void:
	sheets.open_menu(animate)


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


func set_jumps_required(on: bool) -> void:
	jumps_required = on
	note = ""
	_clear_selection()
	persist()
	render()


func set_show_risk(on: bool) -> void:
	show_risk = on
	persist()
	render()


func pick_neighbour(i: int) -> void:
	next_opponent = i
	next_two_player = false
	persist()
	sheets.open_menu(false)


## Two people share this phone from the next game (Dark at the bottom, Light at the top).
func pick_two_player() -> void:
	next_two_player = true
	persist()
	sheets.open_menu(false)


## Starts the next game against neighbour i, as suggested on the result card.
func play_next(i: int) -> void:
	next_opponent = i
	persist()
	new_game_confirmed()


func replay_tips() -> void:
	coach_step = 0
	persist()
	sheets.close_all()
	render()


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	_refresh_legal()
	if title_room > 0.0:
		_fit_title(title_room)
	var opp := P.name_of(opponent)
	var ringed := R.from_squares(legal)
	var dests := _dests()
	var risk_side := to_move if two_player else R.DARK
	var risk: Array = R.at_risk(board, risk_side) if (show_risk and not over) else []
	if two_player:
		opp = "Light"
	board_view.show_view({"board": board, "selected": selected, "ringed": ringed, "dests": dests,
		"last": last_path, "hint": hint_path, "opponent": opp, "risk": risk, "taken": taken_marks,
		"two": two_player, "mover": to_move})
	if two_player:
		opp_plaque.show_text("Light", "Top · Player 2", R.count(board, R.LIGHT), taken_by_them, compact)
		you_plaque.show_text("Dark", "Bottom · Player 1", R.count(board, R.DARK), taken_by_you, compact)
	else:
		opp_plaque.show_text(opp, P.TEMPERAMENTS[opponent], R.count(board, R.LIGHT), taken_by_them, compact)
		you_plaque.show_text("You", "Dark", R.count(board, R.DARK), taken_by_you, compact)
	status_label.text = _status()
	undo_btn.disabled = not _can_undo()
	hint_btn.disabled = not _can_play()
	coach_box.visible = coach_step < P.COACH.size() and not two_player
	coach_label.text = P.COACH[mini(coach_step, P.COACH.size() - 1)]


func _status() -> String:
	if over:
		return _result_line()
	if ai_wait:
		return P.THINKING % P.name_of(opponent)
	if note != "":
		return note
	if two_player:
		if _can_play() and selected < 0 and _jumps_available():
			return "%s: jump required." % side_name(to_move)
		return "%s to move." % side_name(to_move)
	if _can_play() and selected < 0 and _jumps_available():
		return P.JUMP_STATUS
	return P.YOUR_MOVE


func _result_line() -> String:
	if two_player:
		if result == "draw":
			return "A draw."
		return "%s won this game." % ("Dark" if result == "dark" else "Light")
	if result == "win":
		return "You won this game."
	if result == "loss":
		return "%s won this game." % P.name_of(opponent)
	return "A draw."


# ── QA hooks (tools/qa_shot.gd, store capture, tests) ───────────────────────
func qa_reset(seed_value: int) -> void:
	rng.seed = seed_value
	next_opponent = 0
	next_two_player = false
	opponent = 0
	qa_hold = false
	new_game()
	coach_step = P.COACH.size()
	persist()
	render()


## Plays n plies through the game's own tap methods: the player's moves are chosen by
## the Walt-level computer, the neighbour's moves are played as it would play them.
func qa_play_moves(n: int) -> void:
	var held := qa_hold
	qa_hold = true
	for k in n:
		if over:
			break
		if to_move == R.LIGHT:
			_ai_reply()
		else:
			var pick: Dictionary = AI.choose(board, R.DARK, jumps_required, 1, rng)
			_select_move(pick["move"])
	qa_hold = held
	render()


## Two-player plies through the taps: whoever is to move gets the Walt-level choice.
func qa_play_two(n: int) -> void:
	var held := qa_hold
	qa_hold = true
	for k in n:
		if over:
			break
		var pick: Dictionary = AI.choose(board, to_move, jumps_required, 1, rng)
		_select_move(pick["move"])
	qa_hold = held
	render()


func _select_move(mv: Dictionary) -> void:
	var path: Array = mv["path"]
	tap_square(path[0])
	for k in range(1, path.size()):
		if selected < 0:
			break
		tap_square(path[k])


func _stage(pieces: Dictionary, side: int) -> void:
	taken_marks = []
	var vals: Array = []
	vals.resize(32)
	vals.fill(0)
	for k in pieces:
		vals[k] = pieces[k]
	board = vals
	to_move = side
	history = Save.fresh_history(board, side)
	over = false
	result = ""
	ai_wait = false
	ai_token += 1
	last_path = []
	hint_path = []
	note = ""
	_clear_selection()
	render()


## Screenshot and test states. Modes: mid, menu, win, crown, jump, risk, two, two_win, help.
func qa_mode(mode: String) -> void:
	match mode:
		"help":
			qa_reset(3)
			qa_play_moves(4)
			hint()
			open_help()
		"two":
			qa_reset(21)
			next_two_player = true
			new_game()
			coach_step = P.COACH.size()
			persist()
			qa_play_two(5)
		"two_win":
			qa_reset(23)
			next_two_player = true
			new_game()
			coach_step = P.COACH.size()
			# Light's man on 18 jumps Dark's last piece on 22 and lands on 25.
			_stage({18: -1, 22: 1}, R.LIGHT)
			tap_square(18)
			tap_square(25)
		"mid":
			qa_reset(3)
			qa_play_moves(6)
		"menu":
			qa_reset(9)
			qa_play_moves(4)
			sheets.open_menu(false)
		"win":
			qa_reset(7)
			_stage({21: 1, 25: 1, 31: 2, 17: -1}, R.DARK)
			moves_made = 30
			kings_made = 2
			taken_by_you = 10
			taken_by_them = 9
			tap_square(21)
			tap_square(14)
		"crown":
			qa_reset(5)
			qa_hold = true
			_stage({4: 1, 22: -1, 27: 1}, R.DARK)
			tap_square(4)
			tap_square(0)
		"risk":
			qa_reset(13)
			qa_hold = true
			show_risk = true
			_stage({17: -1, 21: -1, 22: 1, 29: 1, 31: 1, 5: -1, 1: -1, 25: 1, 20: 1, 14: -1}, R.LIGHT)
			for m in R.legal_moves(board, R.LIGHT, jumps_required):
				if m["path"] == [17, 26]:
					_play(m, false)
		"jump":
			qa_reset(11)
			qa_hold = true
			_stage({21: 1, 17: -1, 31: 1, 26: 0}, R.DARK)
			tap_square(31)
