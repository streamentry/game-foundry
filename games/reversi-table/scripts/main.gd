extends Control
## Reversi Table: flow and presentation. Rules: rules.gd. Opponents: ai.gd. Board: board.gd, disc.gd.
## Sheets: sheets.gd, help_sheet.gd. Tokens and copy: palette.gd. Identity: ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const BoardView = preload("res://scripts/board.gd")
const DiscView = preload("res://scripts/disc.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const HintReason = preload("res://scripts/hint_reason.gd")
const Save = preload("res://scripts/save.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")

const AI_PAUSE := 0.6
const BANNER_MS := 1.4
const BANNER_SLIDE := 0.12
const COMPACT_HEIGHT := 740.0
const BOARD_MAX := 560.0
const SIDE_MARGIN := 8.0
## Header width that is not title: 14 px pads each side, "?" 52, Menu 96, two 8 px gaps, slack 4.
const HEADER_RESERVED := 14.0 * 2.0 + 52.0 + 96.0 + 8.0 * 2.0 + 4.0

# ── state (persisted) ───────────────────────────────────────────────────────
var board: Array = R.start()
var to_move: int = R.INK
var history: Array = []
var two_player := false
var next_two := false
var opponent := 0
var next_opponent := 0
var over := false
var result := ""
var last_cell := -1
var coach_step := 0
var legal_dots := true
var flip_arrows := true
var reduced_motion := false
# ── not persisted ───────────────────────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var motion := Motion.new()
var hint_cell := -1
var hint_flips: Array = []
var last_hint_why := ""
var note := ""
var ai_wait := false
var ai_token := 0
var banner_on := false
var banner_token := 0
var qa_hold := false
var compact := false
var title_room := 0.0
var f_display: Font
var f_ui: Font
var f_ui_bold: Font
var scroll: ScrollContainer
var margin_box: MarginContainer
var page: VBoxContainer
var title_label: Label
var board_view: BoardView
var sheets: SheetsView
var fx_layer: Control
var sheet_layer: Control
var opp_plaque: Dictionary = {}
var you_plaque: Dictionary = {}
var coach_box: PanelContainer
var coach_label: Label
var status_box: PanelContainer
var status_label: Label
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
	if to_move == R.BONE and not over and not two_player:
		_schedule_ai(0.0)

static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"

func _instant() -> bool:
	return motion.reduced_motion or _headless()

func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 700)
	f_ui = Look.font(P.FONT_UI, 400)
	f_ui_bold = Look.font(P.FONT_UI_BOLD, 700)

# ── persistence ─────────────────────────────────────────────────────────────
## Loads the saved game; a save that fails validation starts a fresh game.
func _load() -> void:
	var d: Dictionary = Save.parse(Save.read())
	if d.is_empty():
		_fresh()
		return
	board = d["board"]
	history = d["history"]
	to_move = int(d["side"])
	two_player = d["mode"] == "two"
	next_two = d["next_mode"] == "two"
	opponent = int(d["level"])
	next_opponent = int(d["next_level"])
	coach_step = int(d["coach_step"])
	legal_dots = bool(d["legal_dots"])
	flip_arrows = bool(d["flip_arrows"])
	reduced_motion = bool(d["reduced_motion"])
	last_cell = int(history[history.size() - 1]["last"])
	_refresh_over()

func _fresh() -> void:
	board = R.start()
	to_move = R.INK
	history = [{"board": board, "side": to_move, "last": -1}]
	over = false

## Makes the stored side agree with the board (a side with no move passes).
func _refresh_over() -> void:
	if R.is_over(board):
		to_move = 0
	elif to_move == 0:
		to_move = R.INK if R.has_move(board, R.INK) else R.BONE
	elif not R.has_move(board, to_move):
		to_move = -to_move
	over = to_move == 0
	history = history.duplicate()
	var top: Dictionary = history[history.size() - 1]
	history[history.size() - 1] = {"board": board, "side": to_move, "last": top["last"]}

func _persist() -> void:
	var trimmed: Array = history.slice(maxi(0, history.size() - Save.SAVE_HISTORY))
	Save.write({"board": board, "side_to_move": to_move, "mode": _mode_name(two_player),
		"level": opponent, "next_mode": _mode_name(next_two), "next_level": next_opponent,
		"history": trimmed, "counts": [R.count(board, R.INK), R.count(board, R.BONE)],
		"coach_step": coach_step,
		"settings": {"legal_dots": legal_dots, "flip_arrows": flip_arrows, "reduced_motion": reduced_motion}})

static func _mode_name(two: bool) -> String:
	return "two" if two else "neighbour"

func read_data() -> Dictionary:
	return Save.read()

# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.WALNUT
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
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_box.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	opp_plaque = _plaque()
	coach_box = _build_coach()
	board_view = BoardView.new()
	board_view.build()
	board_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board_view.cell_pressed.connect(tap_cell)
	page.add_child(board_view)
	you_plaque = _plaque()
	_build_status()
	_build_actions()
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

## Board 8 px from each edge, capped at BOARD_MAX; the scroll bar's width is given back (44 px cells).
func _layout() -> void:
	var vw := get_viewport_rect().size.x
	var m := maxf(SIDE_MARGIN, (vw - BOARD_MAX) / 2.0)
	margin_box.add_theme_constant_override("margin_left", int(m))
	margin_box.add_theme_constant_override("margin_right", int(m))
	var bar := scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var side := floorf(vw - 2.0 * m - bar)
	board_view.fit(side)
	compact = get_viewport_rect().size.y < COMPACT_HEIGHT
	_fit_title(vw - 2.0 * m - bar - HEADER_RESERVED)
	page.add_theme_constant_override("separation", 8 if compact else 10)
	margin_box.add_theme_constant_override("margin_top", 6 if compact else 10)
	render()

## Largest title size from 30 down to 18 that fits `room` on one line.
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
	title_label = Look.label(head, "Reversi Table", f_display, 30, P.BONE, HORIZONTAL_ALIGNMENT_LEFT, false)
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
	var states := {"normal": Look.key(P.WALNUT_DEEP, 26, P.EDGE, 2),
		"hover": Look.key(Color("#34291F"), 26, P.EDGE, 2),
		"pressed": Look.key(Color("#1A1411"), 26, P.EDGE, 1),
		"disabled": Look.box(P.WALNUT, 26, P.EDGE, 1),
		"focus": Look.focus_ring(P.LAMP, 26), "ink": P.BONE, "ink_disabled": Color("#9C8F80")}
	Look.dress(b, states, f_ui_bold, 22)
	b.pressed.connect(open_help)
	parent.add_child(b)

## One player's plaque: a disc, a name line, the colour line and the disc count.
func _plaque() -> Dictionary:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 16, P.EDGE, 1, P.SHADOW, 10, Vector2(0, 4), Vector4(14, 10, 14, 10)))
	page.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var disc := DiscView.new()
	disc.custom_minimum_size = Vector2(30, 30)
	row.add_child(disc)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var count := Look.label(row, "", f_display, 24, P.LAMP, HORIZONTAL_ALIGNMENT_RIGHT, false)
	return {"panel": panel, "disc": disc, "title": Look.label(left, "", f_ui_bold, 18, P.BONE), "sub": Look.label(left, "", f_ui, 16, P.SMOKE), "count": count}

func _build_coach() -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 16, P.LAMP, 2, P.SHADOW, 8, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	page.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	coach_label = Look.label(v, "", f_ui, 17, P.BONE)
	SheetsView.make_button(v, "Got it", _got_it, true, Vector2(0, 48), f_ui_bold)
	return box

func _build_status() -> void:
	status_box = PanelContainer.new()
	status_box.offset_transform_enabled = true
	status_label = Look.label(null, "", f_ui_bold, 18, P.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	status_box.add_child(status_label)
	_pad(status_box, 14)

func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = SheetsView.make_button(row, "Undo", undo, false, Vector2(0, 52), f_ui_bold)
	hint_btn = SheetsView.make_button(row, "Hint", hint, false, Vector2(0, 52), f_ui_bold)
	SheetsView.make_button(row, "New game", _on_new_game, false, Vector2(0, 52), f_ui_bold)

func _can_play() -> bool:
	return not over and not ai_wait and (to_move == R.INK or two_player)

func _can_undo() -> bool:
	if over or history.size() < 2:
		return false
	return true if two_player else _can_play()

## The legal moves of the side to move, as cell -> flip count. Empty when the player cannot move.
func _legal_map() -> Dictionary:
	var out := {}
	if not _can_play():
		return out
	for m in R.legal_moves(board, to_move):
		out[int(m["cell"])] = (m["flips"] as Array).size()
	return out

## The legal move for `side` onto `cell`, or {} when there is none.
func _move_for(side: int, cell: int) -> Dictionary:
	if over or side == 0:
		return {}
	for m in R.legal_moves(board, side):
		if int(m["cell"]) == cell:
			return m
	return {}

# ── taps ────────────────────────────────────────────────────────────────────
## One square tapped: place a disc if that is legal, otherwise refuse with one short reason.
func tap_cell(i: int) -> void:
	board_view.finish_playback()
	if over:
		render()
		return
	if not _can_play():
		note = P.THINKING % P.name_of(opponent) if ai_wait else P.YOUR_MOVE
		render()
		return
	note = ""
	hint_cell = -1
	hint_flips = []
	motion.press(board_view.button(i))
	if not _move_for(to_move, i).is_empty():
		_commit(to_move, i, true)
		return
	note = P.TAKEN if board[i] != 0 else P.NO_FLIP
	motion.shake(board_view.button(i))
	render()

## Plays `cell` for `side` in the state at once. The flips are then replayed cosmetically.
func _commit(side: int, cell: int, by_player: bool) -> void:
	var mv: Dictionary = _move_for(side, cell)
	if mv.is_empty():
		return
	var flips: Array = mv["flips"]
	var before: Array = board
	var after: Array = R.apply(board, side, cell)
	var nxt: int = R.next_side(after, side)
	var passed := nxt == side
	board = after
	to_move = nxt
	over = nxt == 0
	last_cell = cell
	history = history + [{"board": after, "side": nxt, "last": cell}]
	ai_wait = false
	_coach_on_move(by_player, passed)
	if passed:
		note = _pass_note(-side)
		_show_banner()
	elif P.CORNERS.has(cell):
		note = P.CORNER_YOU if by_player else P.CORNER_COMPUTER % P.name_of(opponent)
	var groups: Array = BoardView.ring_groups(cell, flips)
	var dur := board_view.play_flips(before, cell, side, groups, _instant())
	motion.pop(board_view.button(cell))
	if P.CORNERS.has(cell):
		_corner_moment(cell)
	_persist()
	render()
	if over:
		_finish(dur)
	elif not two_player and to_move == R.BONE:
		_schedule_ai(dur)

## The coach advances on the real actions it teaches: the first placement, the second, and a pass.
func _coach_on_move(by_player: bool, passed: bool) -> void:
	if passed and coach_step == 2:
		coach_step = 3
	if by_player and not two_player:
		if coach_step == 0:
			coach_step = 1
		elif coach_step == 1:
			coach_step = 2

func _pass_note(passer: int) -> String:
	if two_player:
		return P.PASS_TWO % [P.colour(passer), P.colour(-passer)]
	if passer == R.BONE:
		return P.PASS_COMPUTER % P.name_of(opponent)
	return P.PASS_YOU % P.name_of(opponent)

## Pass banner: the status line takes a LAMP edge for 1.4 s; the text stays until the next action.
func _show_banner() -> void:
	banner_on = true
	banner_token += 1
	var tok := banner_token
	if not _instant():
		status_box.offset_transform_position = Vector2(0, 14)
		create_tween().tween_property(status_box, "offset_transform_position", Vector2.ZERO, BANNER_SLIDE)
	get_tree().create_timer(BANNER_MS).timeout.connect(_end_banner.bind(tok))

func _end_banner(tok: int) -> void:
	if tok == banner_token:
		banner_on = false
		render()

## A corner taken: a chime and a brief LAMP ring around the square (the signature moment).
func _corner_moment(cell: int) -> void:
	Feedback.play("chime", fx_layer)
	if _instant():
		return
	var ring := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = P.LAMP
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(40)
	ring.add_theme_stylebox_override("panel", sb)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = Vector2(64, 64)
	ring.pivot_offset = Vector2(32, 32)
	ring.position = board_view.centre_global(cell) - fx_layer.get_global_rect().position - Vector2(32, 32)
	fx_layer.add_child(ring)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(1.6, 1.6), 0.5)
	tw.tween_property(ring, "modulate:a", 0.0, 0.5)
	tw.chain().tween_callback(ring.queue_free)

# ── computer ────────────────────────────────────────────────────────────────
## The computer's reply is applied at once; its flips are replayed afterwards.
func _schedule_ai(extra: float) -> void:
	if qa_hold or over or two_player or to_move != R.BONE:
		render()
		return
	ai_wait = true
	ai_token += 1
	var tok := ai_token
	render()
	var delay := 0.0 if _headless() else AI_PAUSE + extra
	get_tree().create_timer(delay).timeout.connect(_on_ai_timer.bind(tok))

func _on_ai_timer(tok: int) -> void:
	if tok != ai_token or over:
		return
	_ai_reply()

func _ai_reply() -> void:
	ai_wait = false
	if over or to_move != R.BONE:
		render()
		return
	var cell: int = AI.choose(board, R.BONE, opponent, rng)
	if _move_for(R.BONE, cell).is_empty():
		# Cannot happen while rules.gd and ai.gd agree; hand the turn back rather than wedge.
		to_move = R.next_side(board, R.BONE)
		over = to_move == 0
		render()
		if over:
			_finish(0.0)
		return
	_commit(R.BONE, cell, false)

func _finish(delay: float) -> void:
	ai_wait = false
	ai_token += 1
	var ink := R.count(board, R.INK)
	var bone := R.count(board, R.BONE)
	result = "ink" if ink > bone else ("bone" if bone > ink else "draw")
	render()
	if result == "ink":
		motion.sweep(board_view.buttons, P.LAMP)
		motion.celebrate(fx_layer, board_view.get_global_rect().get_center(), [P.LAMP, P.PERSIMMON, P.BONE])
	if delay <= 0.0:
		_show_result(ink, bone)
	else:
		get_tree().create_timer(delay).timeout.connect(_show_result.bind(ink, bone))

func _show_result(ink: int, bone: int) -> void:
	if over:
		sheets.show_result(result, ink, bone)

# ── buttons ─────────────────────────────────────────────────────────────────
## Takes back your move and the computer's reply (all the way to your last turn).
func undo() -> void:
	board_view.finish_playback()
	note = ""
	hint_cell = -1
	hint_flips = []
	if not _can_undo():
		render()
		return
	var h: Array = history.duplicate()
	h.pop_back()
	if not two_player:
		while h.size() > 1 and int(h[h.size() - 1]["side"]) != R.INK:
			h.pop_back()
	history = h
	var e: Dictionary = h[h.size() - 1]
	board = e["board"]
	to_move = int(e["side"])
	last_cell = int(e["last"])
	over = false
	ai_wait = false
	ai_token += 1
	_persist()
	render()

## Shows Odile's best move for the side to move; its reason waits under "Why?".
func hint() -> void:
	board_view.finish_playback()
	note = ""
	hint_cell = -1
	hint_flips = []
	if _can_play():
		var side := to_move
		var cell: int = AI.choose(board, side, 2, rng)
		var mv: Dictionary = _move_for(side, cell)
		if not mv.is_empty():
			hint_cell = cell
			hint_flips = mv["flips"]
			last_hint_why = HintReason.reason(board, side, cell)
			note = P.HINT_TWO % P.colour(side) if two_player else P.HINT_NEIGHBOUR
	render()

func open_help() -> void:
	sheets.show_help(last_hint_why, get_viewport().gui_get_focus_owner())

func close_help() -> void:
	sheets.close_all()

func _got_it() -> void:
	coach_step = P.COACH.size()
	_persist()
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
	board_view.finish_playback()
	two_player = next_two
	opponent = next_opponent
	board = R.start()
	to_move = R.INK
	history = [{"board": board, "side": to_move, "last": -1}]
	over = false
	result = ""
	last_cell = -1
	hint_cell = -1
	hint_flips = []
	last_hint_why = ""
	note = ""
	ai_wait = false
	ai_token += 1
	banner_on = false
	banner_token += 1
	_persist()
	render()

func open_menu(animate: bool = true) -> void:
	sheets.open_menu(animate)

func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	_persist()

func set_legal_dots(on: bool) -> void:
	legal_dots = on
	_persist()
	render()

func set_flip_arrows(on: bool) -> void:
	flip_arrows = on
	_persist()
	render()

func pick_neighbour(i: int) -> void:
	next_opponent = i
	next_two = false
	_persist()
	sheets.open_menu(false)

## Two people share this phone from the next game (Ink at the bottom, Bone at the top).
func pick_two_player() -> void:
	next_two = true
	_persist()
	sheets.open_menu(false)

func replay_tips() -> void:
	coach_step = 0
	_persist()
	sheets.close_all()
	render()

# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if title_room > 0.0:
		_fit_title(title_room)
	board_view.show_view({"board": board, "legal": _legal_map(), "last": last_cell, "hint": hint_cell,
		"flips": hint_flips, "dots": legal_dots, "arrows": flip_arrows})
	_refresh_plaques()
	status_label.text = _status()
	status_box.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 14,
		P.LAMP if banner_on else P.EDGE, 2 if banner_on else 1))
	undo_btn.disabled = not _can_undo()
	hint_btn.disabled = not _can_play()
	coach_box.visible = coach_step < P.COACH.size() and not two_player
	coach_label.text = P.COACH[mini(coach_step, P.COACH.size() - 1)]

func _refresh_plaques() -> void:
	var opp_title := "Bone · Player 2" if two_player else "%s · %s" % [P.NEIGHBOURS[opponent], P.TEMPERAMENTS[opponent]]
	var you_title := "Ink · Player 1" if two_player else "You · Ink"
	_fill_plaque(opp_plaque, opp_title, "Bone discs", R.count(board, R.BONE), R.BONE)
	_fill_plaque(you_plaque, you_title, "Ink discs", R.count(board, R.INK), R.INK)

func _fill_plaque(p: Dictionary, title: String, sub: String, count: int, side: int) -> void:
	var t: Label = p["title"]
	var s: Label = p["sub"]
	var c: Label = p["count"]
	t.text = title
	s.text = sub
	s.visible = not compact
	c.text = str(count)
	c.accessibility_name = "%d %s" % [count, sub.to_lower()]
	var d: DiscView = p["disc"]
	d.snap(side)

func _status() -> String:
	if over:
		return _result_line()
	if ai_wait:
		return P.THINKING % P.name_of(opponent)
	if note != "":
		return note
	if two_player:
		return P.TURN % P.colour(to_move)
	return P.YOUR_MOVE

func _result_line() -> String:
	var ink := R.count(board, R.INK)
	var bone := R.count(board, R.BONE)
	if result == "draw":
		return "A draw, %d–%d." % [ink, bone]
	var ink_won := result == "ink"
	var score := "%d–%d" % [ink, bone] if ink_won else "%d–%d" % [bone, ink]
	if two_player:
		return "%s won %s." % [P.colour(1 if ink_won else -1), score]
	return "You won %s." % score if ink_won else "%s won %s." % [P.name_of(opponent), score]

# ── QA hooks (tools/qa_shot.gd, store capture, tests) ───────────────────────
func qa_reset(seed_value: int) -> void:
	rng.seed = seed_value
	next_opponent = 0
	next_two = false
	qa_hold = false
	sheets.close_all()
	new_game()
	coach_step = P.COACH.size()
	_persist()
	render()

## Plays up to n plies through the game's own tap and reply methods.
func qa_play_moves(n: int) -> void:
	var held := qa_hold
	qa_hold = true
	for k in n:
		if over:
			break
		if to_move == R.BONE and not two_player:
			_ai_reply()
		else:
			var cell: int = AI.choose(board, to_move, 0, rng)
			if cell < 0:
				break
			tap_cell(cell)
	qa_hold = held
	render()

## Screenshot and test states: mid, menu, help, win, corner, pass, two.
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(3)
			qa_play_moves(10)
		"menu":
			qa_reset(9)
			qa_play_moves(6)
			sheets.open_menu(false)
		"help":
			qa_reset(3)
			qa_play_moves(6)
			hint()
			open_help()
		"win":
			for s in range(1, 80):
				qa_reset(s)
				qa_play_moves(200)
				if over and R.count(board, R.INK) > R.count(board, R.BONE):
					break
		"corner":
			qa_reset(5)
			_stage(_find_position(false))
		"pass":
			qa_reset(13)
			_stage(_find_position(true))
		"two":
			qa_reset(21)
			next_two = true
			new_game()
			qa_play_moves(8)

## A board with Ink to move, then Ink plays the found cell through the normal tap path.
func _stage(found: Dictionary) -> void:
	if found.is_empty():
		return
	board_view.finish_playback()
	board = found["board"]
	to_move = R.INK
	over = false
	result = ""
	history = [{"board": board, "side": R.INK, "last": -1}]
	last_cell = -1
	hint_cell = -1
	hint_flips = []
	note = ""
	ai_wait = false
	ai_token += 1
	render()
	tap_cell(int(found["cell"]))

## Seeded random games until Ink has a pass-forcing or corner move; returns {board, cell} or {}.
func _find_position(want_pass: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for g in 300:
		var b: Array = R.start()
		var side := R.INK
		for ply in 120:
			var moves: Array = R.legal_moves(b, side)
			if moves.is_empty():
				break
			if side == R.INK:
				for m in moves:
					var c: int = int(m["cell"])
					var hit: bool = R.next_side(R.apply(b, R.INK, c), R.INK) == R.INK if want_pass else P.CORNERS.has(c)
					if hit:
						return {"board": b, "cell": c}
			var pick: Dictionary = moves[r.randi_range(0, moves.size() - 1)]
			b = R.apply(b, side, int(pick["cell"]))
			side = R.next_side(b, side)
			if side == 0:
				break
	return {}
