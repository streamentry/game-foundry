extends Control
## Reversi Table: flow and presentation. Rules: rules.gd. Opponents: ai.gd. Board: board.gd, disc.gd.
## Sheets: sheets.gd, help_sheet.gd. Tokens and copy: palette.gd. Identity: ../DESIGN.md.

const RELEASE := 2  # raise with every store release (review request limit)

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const BoardView = preload("res://scripts/board.gd")
const DiscView = preload("res://scripts/disc.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HintReason = preload("res://scripts/hint_reason.gd")
const Save = preload("res://scripts/save.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Words = preload("res://scripts/words.gd")
const Screen = preload("res://scripts/screen.gd")
const T = preload("res://scripts/i18n.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Nudges = preload("res://scripts/nudges.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const AI_PAUSE := 0.6
const BANNER_MS := 1.4
const BANNER_SLIDE := 0.12
const AGAIN_GAP := 0.5
const COMPACT_HEIGHT := 740.0
const BOARD_MAX := 560.0
const SIDE_MARGIN := 8.0
const MARGIN_TOP := 6
const MARGIN_BOTTOM := 8
const SEP := 8
const PLAQUE_GAP := 8
## Header width that is not title: 14 px pads each side, "?" 48, Menu 96, two 8 px gaps, slack 4.
const HEADER_RESERVED := 14.0 * 2.0 + 48.0 + 96.0 + 8.0 * 2.0 + 4.0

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
var lang := ""  # a code from i18n.gd, "" for the device's language
var records: Dictionary = {}  # finished games per neighbour: "0".."2" -> {played, won, drawn}
var finished := 0
var two_played := 0
var counted := false  # the finished game on the board is already in the records
# ── not persisted ───────────────────────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var hint_cell := -1
var hint_flips: Array = []
var last_hint: Dictionary = {}  # hint_reason.gd explain() for the position on the board, or {}
var using_keys := false  # a keyboard was used last, so focus should show
var note := ""
var ai_wait := false
var result_waiting := false  # the game ended while a sheet was open
var ai_token := 0
var banner_on := false
var banner_token := 0
var qa_hold := false  # staged states: the computer does not answer
var qa_timed := false  # tests only: play Again's moves over time even when headless
var compact := false
var title_room := 0.0
var text_k := 1.0
var _laid_large := false
var _again_on := false
var _again_steps: Array = []
var _again_shown := 0
var _again_token := 0
var f_display: Font
var f_ui: Font
var f_ui_bold: Font
var scroll: ScrollContainer
var margin_box: MarginContainer
var page: VBoxContainer
var title_label: Label
var plaques_row: HBoxContainer
var holder: Control
var gaps: Array[Control] = []
var board_view: BoardView
var sheets: SheetsView
var fx_layer: Control
var sheet_layer: Control
var opp_plaque: Dictionary = {}
var you_plaque: Dictionary = {}
var status_box: Panel
var status_label: Label
var undo_btn: Button
var hint_btn: Button
var again_btn: Button
var new_btn: Button

func _ready() -> void:
	motion.owner = self
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	rng.randomize()
	review.load_state()
	_adopt(Save.parse(Save.read()))
	rebuild()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_resume()

## Picks the loaded game up: the computer's turn, or a finished game not yet in the records.
func _resume() -> void:
	if over:
		_count_game()
		render()
	elif to_move == R.BONE and not two_player:
		_schedule_ai(0.0)

static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"

func _instant() -> bool:
	return motion.reduced_motion or (_headless() and not qa_timed)

# ── persistence ─────────────────────────────────────────────────────────────
## Takes over a validated state from save.gd (at launch, or a restored backup). {} is a first launch.
func _adopt(d: Dictionary) -> void:
	if d.is_empty():
		d = Save.defaults()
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
	motion.reduced_motion = reduced_motion
	lang = d["lang"]
	records = d["records"]
	finished = int(d["finished"])
	two_played = int(d["two_played"])
	counted = bool(d["counted"])
	last_cell = int(history[history.size() - 1]["last"])
	_refresh_over()

## Replaces the game, records and settings with a backup's. False when the text is not one.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	_new_position()
	Save.apply_display(text)
	_adopt(d)
	_persist()
	rebuild()
	_resume()
	return true

## Makes the stored side agree with the board (a side with no move passes).
func _refresh_over() -> void:
	if R.is_over(board):
		to_move = 0
	elif to_move == 0:
		to_move = R.INK if R.has_move(board, R.INK) else R.BONE
	elif not R.has_move(board, to_move):
		to_move = -to_move
	over = to_move == 0
	result = _outcome() if over else ""
	history = history.duplicate()
	var top: Dictionary = history[history.size() - 1]
	history[history.size() - 1] = {"board": board, "side": to_move, "last": top["last"]}

func _persist() -> void:
	Save.write(state())

## Everything that is saved, and what a backup holds.
func state() -> Dictionary:
	var trimmed: Array = history.slice(maxi(0, history.size() - Save.SAVE_HISTORY))
	return {"board": board, "side_to_move": to_move, "mode": _mode_name(two_player),
		"level": opponent, "next_mode": _mode_name(next_two), "next_level": next_opponent,
		"history": trimmed, "counts": [R.count(board, R.INK), R.count(board, R.BONE)],
		"coach_step": coach_step,
		"settings": {"legal_dots": legal_dots, "flip_arrows": flip_arrows, "reduced_motion": reduced_motion},
		"lang": lang, "records": records, "finished": finished, "two_played": two_played, "counted": counted}

static func _mode_name(two: bool) -> String:
	return "two" if two else "neighbour"
func read_data() -> Dictionary:
	return Save.read()

# ── layout ──────────────────────────────────────────────────────────────────
## Builds the screen, or builds it again for another language. The game carries on.
func rebuild() -> void:
	_stop_again()
	note = ""
	hint_cell = -1
	hint_flips = []
	T.apply(lang)
	f_display = Look.font(P.FONT_DISPLAY, 700)
	f_ui = Look.font(P.FONT_UI, 400)
	f_ui_bold = Look.font(P.FONT_UI_BOLD, 700)
	if not T.attach_fallbacks([f_ui, f_ui_bold, f_display]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	board_view = Screen.clear(self, board_view)
	_build()
	Display.apply(self)
	_layout()

func set_language(code: String) -> void:
	lang = code
	_persist()
	rebuild()

## One column: header, plaques row, board (centred in the free height), status line, action row.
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
	margin_box.add_theme_constant_override("margin_top", MARGIN_TOP)
	margin_box.add_theme_constant_override("margin_bottom", MARGIN_BOTTOM)
	scroll.add_child(margin_box)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", SEP)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_box.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	plaques_row = HBoxContainer.new()
	plaques_row.add_theme_constant_override("separation", PLAQUE_GAP)
	page.add_child(plaques_row)
	you_plaque = DiscView.make_plaque(plaques_row, f_ui, f_ui_bold, f_display)
	opp_plaque = DiscView.make_plaque(plaques_row, f_ui, f_ui_bold, f_display)
	# On tall screens the board and its status line stay together, with the free height around them.
	gaps = [Screen.gap(), Screen.gap()]
	page.add_child(gaps[0])
	holder = Control.new()
	holder.layout_direction = Control.LAYOUT_DIRECTION_LTR  # a board is never mirrored
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(holder)
	board_view = BoardView.new()
	board_view.build()
	board_view.cell_pressed.connect(tap_cell)
	holder.add_child(board_view)
	holder.resized.connect(BoardView.centre_in.bind(holder, board_view))
	# A plain Panel: its height is the fixed two-line minimum, not the wrapped text's height.
	status_box = Panel.new()
	status_box.offset_transform_enabled = true
	status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label = Look.label(status_box, "", f_ui_bold, 18, P.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	page.add_child(status_box)
	page.add_child(gaps[1])
	# A flow: with Larger text, long words take a second row instead of leaving the screen.
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	page.add_child(row)
	undo_btn = SheetsView.make_button(row, T.t("Undo"), undo, false, Vector2(0, 48), f_ui_bold)
	hint_btn = SheetsView.make_button(row, T.t("Hint"), hint, false, Vector2(0, 48), f_ui_bold)
	again_btn = SheetsView.make_button(row, T.t("Again"), again, false, Vector2(0, 48), f_ui_bold)
	new_btn = SheetsView.make_button(row, T.t("New game"), _on_new_game, true, Vector2(0, 48), f_ui_bold)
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

## Twice: rows that wrap know their height only after the first pass.
func _layout() -> void:
	_fit_column()
	_fit_column.call_deferred()

## Fits the column: the board is the largest square that fits the width and the height left over.
func _fit_column() -> void:
	_laid_large = Display.large_text
	var view := get_viewport_rect().size
	var m := maxf(SIDE_MARGIN, (view.x - BOARD_MAX) / 2.0)
	var bar := scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var width := floorf(view.x - 2.0 * m - bar)
	compact = view.y < COMPACT_HEIGHT
	text_k = Display.LARGE_SCALE if Display.large_text else 1.0
	margin_box.add_theme_constant_override("margin_left", int(m))
	margin_box.add_theme_constant_override("margin_right", int(m))
	for g in gaps:
		g.visible = not compact
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
	_fit_title(width - HEADER_RESERVED)
	_size_rows()
	var side := BoardView.side_for(width, view.y - MARGIN_TOP - MARGIN_BOTTOM - BoardView.stacked_height(page.get_children(), holder, SEP),
		BoardView.LARGE_SIDE if Display.large_text else BoardView.MIN_SIDE)
	board_view.fit(side)
	holder.custom_minimum_size = Vector2(0, side)
	BoardView.centre_in(holder, board_view)
	render()

## The status line holds two lines (three with Larger text) whatever the text.
func _size_rows() -> void:
	status_box.custom_minimum_size.y = ceilf((3.0 if Display.large_text else 2.0) * f_ui_bold.get_height(_px(18))) + 22.0

func _px(base: int) -> int:
	return int(round(base * text_k))

## Largest title size from 30 down to 18 that fits `room` on one line.
func _fit_title(room: float) -> void:
	title_room = room
	var base := 30
	while base > 18 and f_display.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(base)).x > room:
		base -= 1
	title_label.set_meta(&"_display_px", base)
	title_label.add_theme_font_size_override("font_size", _px(base))

func _build_header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_child(head)
	page.add_child(pad)
	title_label = Look.label(head, "Reversi Table", f_display, 30, P.BONE, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true  # _fit_title makes it fit; for a frame before that it must not widen the page
	HelpSheet.help_button(head, f_ui_bold, open_help)
	var menu_b := SheetsView.make_button(head, T.t("Menu"), open_menu.bind(true), false, Vector2(96, 48), f_ui_bold)
	menu_b.size_flags_horizontal = Control.SIZE_SHRINK_END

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

# ── taps ────────────────────────────────────────────────────────────────────
## One square tapped: place a disc if that is legal, otherwise refuse with one short reason.
func tap_cell(i: int) -> void:
	_stop_again()
	board_view.finish_playback()
	if over:
		render()
		return
	if not _can_play():
		render()
		return
	note = ""
	hint_cell = -1
	hint_flips = []
	motion.press(board_view.button(i))
	if not R.move_for(board, to_move, i).is_empty():
		_commit(to_move, i, true)
		return
	note = T.t(P.TAKEN) if board[i] != 0 else T.t(P.NO_FLIP)
	motion.shake(board_view.button(i))
	render()

## Plays `cell` for `side` in the state at once. The flips are then replayed cosmetically.
func _commit(side: int, cell: int, by_player: bool) -> void:
	var mv: Dictionary = R.move_for(board, side, cell)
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
	last_hint = {}
	history = history + [{"board": after, "side": nxt, "last": cell}]
	ai_wait = false
	_coach_on_move(by_player, passed)
	note = ""
	if passed:
		note = Words.pass_note(-side, two_player, opponent)
		_show_banner()
	elif P.CORNERS.has(cell):
		note = Words.corner_note(by_player, two_player, side, opponent)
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
	if not _instant():
		BoardView.corner_ring(fx_layer, board_view.centre_global(cell))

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
	if R.move_for(board, R.BONE, cell).is_empty():
		# Cannot happen while rules.gd and ai.gd agree; hand the turn back rather than wedge.
		to_move = R.next_side(board, R.BONE)
		over = to_move == 0
		render()
		if over:
			_finish(0.0)
		return
	_commit(R.BONE, cell, false)

func _outcome() -> String:
	var lead := R.count(board, R.INK) - R.count(board, R.BONE)
	return "ink" if lead > 0 else ("bone" if lead < 0 else "draw")

## Puts the finished game on the board into the records, once.
func _count_game() -> void:
	if counted:
		return
	counted = true
	finished += 1
	if two_player:
		two_played += 1
	else:
		records = Save.with_game(records, opponent, result)
	review.record_completion(review.completions() + 1)
	_persist()

## The result was read and closed: the one pause where the store's own review request may show.
## The bridge keeps the limits; without the native add-on nothing happens.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, over and not ai_wait)

func _finish(delay: float) -> void:
	ai_wait = false
	ai_token += 1
	result = _outcome()
	_count_game()
	render()
	if result == "ink":
		motion.sweep(board_view.buttons, P.LAMP)
		motion.celebrate(fx_layer, board_view.get_global_rect().get_center(), [P.LAMP, P.PERSIMMON, P.BONE])
	if delay <= 0.0:
		_show_result(ai_token)
	else:
		get_tree().create_timer(delay).timeout.connect(_show_result.bind(ai_token))

## A sheet someone is reading is not replaced; the result waits until it closes.
func _show_result(token: int) -> void:
	if not over or token != ai_token:
		return
	result_waiting = sheet_layer.get_child_count() > 0
	if not result_waiting:
		show_result_now()

func show_result_now() -> void:
	if over:
		sheets.show_result(result, R.count(board, R.INK), R.count(board, R.BONE))

# ── buttons ─────────────────────────────────────────────────────────────────
## Takes back your move and the computer's reply (all the way to your last turn).
func undo() -> void:
	_stop_again()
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
	last_hint = {}
	over = false
	ai_wait = false
	ai_token += 1
	_persist()
	render()

## Shows Odile's best move for the side to move; its reason waits under "Why?".
func hint() -> void:
	_stop_again()
	board_view.finish_playback()
	note = ""
	hint_cell = -1
	hint_flips = []
	if _can_play():
		var side := to_move
		var cell: int = AI.choose(board, side, 2, rng)
		var mv: Dictionary = R.move_for(board, side, cell)
		if not mv.is_empty():
			hint_cell = cell
			hint_flips = mv["flips"]
			last_hint = HintReason.explain(board, side, cell)
			note = T.t(P.HINT_TWO) % Words.side(side) if two_player else T.t(P.HINT_NEIGHBOUR)
	render()

## Replays the other side's last turn. The state, history and save do not change; a tap ends it.
func again() -> void:
	_stop_again()
	board_view.finish_playback()
	note = ""
	hint_cell = -1
	hint_flips = []
	var turn: Array = BoardView.last_turn(history)
	if turn.is_empty() or over or ai_wait:
		render()
		return
	for i in turn.size():
		turn[i]["after"] = turn[i + 1]["before"] if i + 1 < turn.size() else board
	_again_steps = turn
	note = T.t(P.AGAIN_TWO) if two_player else T.t(P.AGAIN_LINE) % P.name_of(opponent)
	_again_token += 1
	if _instant():
		render()
		return
	_again_on = true
	_again_shown = 0
	_again_play(_again_token, 0)

## Plays replay step i (flips ring by ring), then waits 0.5 s before step i + 1.
func _again_play(tok: int, i: int) -> void:
	if tok != _again_token or not _again_on:
		return
	if i >= _again_steps.size():
		_stop_again()
		render()
		return
	var st: Dictionary = _again_steps[i]
	var cell := int(st["cell"])
	_again_shown = i + 1
	var groups: Array = BoardView.ring_groups(cell, st["flips"])
	var dur := board_view.play_flips(st["before"], cell, int(st["side"]), groups, false, st["after"])
	render()
	get_tree().create_timer(dur + AGAIN_GAP).timeout.connect(_again_play.bind(tok, i + 1))

## Ends a replay in progress (no-op otherwise); the board snaps to the real position.
func _stop_again() -> void:
	if not _again_on:
		return
	_again_token += 1
	_again_on = false
	_again_shown = 0
	board_view.finish_playback()

func open_help() -> void:
	sheets.show_help(why_text(), get_viewport().gui_get_focus_owner())

## The reason for the last hint, "" when the position it was for is gone.
func why_text() -> String:
	if last_hint.is_empty():
		return ""
	return T.t(last_hint["text"]) if last_hint["args"].is_empty() else T.t(last_hint["text"]) % last_hint["args"]

func _on_new_game() -> void:
	if over or history.size() < 2:
		new_game_confirmed()
	else:
		sheets.confirm_new_game()

func new_game_confirmed() -> void:
	result_waiting = false
	sheets.close_all()
	new_game()

func new_game() -> void:
	_new_position()
	two_player = next_two
	opponent = next_opponent
	board = R.start()
	to_move = R.INK
	history = [{"board": board, "side": to_move, "last": -1}]
	_persist()
	render()

## Clears everything that belongs to the position on the board.
func _new_position() -> void:
	_stop_again()
	board_view.finish_playback()
	over = false
	result = ""
	result_waiting = false
	counted = false
	last_cell = -1
	hint_cell = -1
	hint_flips = []
	last_hint = {}
	note = ""
	ai_wait = false
	ai_token += 1
	banner_on = false
	banner_token += 1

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
	sheets.open_menu(false, "Neighbour%d" % i)

## Two people share this phone from the next game (Ink at the bottom, Bone at the top).
func pick_two_player() -> void:
	next_two = true
	_persist()
	sheets.open_menu(false, "TwoPlayers")

func replay_tips() -> void:
	coach_step = 0
	legal_dots = true  # the first tip speaks of them
	_persist()
	sheets.close_all()
	render()

# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if Display.large_text != _laid_large:
		_layout()
		return
	if title_room > 0.0:
		_fit_title(title_room)
	var shown: Array = board
	var last := last_cell
	var legal := _legal_map()
	if _again_on and _again_shown > 0:
		var st: Dictionary = _again_steps[_again_shown - 1]
		shown = st["after"]
		last = int(st["cell"])
		legal = {}
	board_view.show_view({"board": shown, "legal": legal, "last": last, "hint": hint_cell,
		"flips": hint_flips, "dots": legal_dots, "arrows": flip_arrows, "numbers": _numbers()})
	Words.fill_plaques(self)
	status_label.text = Words.status(self)
	var lamp := banner_on or coach_showing()
	status_box.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 14,
		P.LAMP if lamp else P.EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 8, 14, 8)))
	undo_btn.disabled = not _can_undo()
	hint_btn.disabled = not _can_play()
	again_btn.disabled = over or ai_wait or BoardView.last_turn(history).is_empty()
	hint_btn.visible = not over
	again_btn.visible = not over
	new_btn.visible = over

## Replay numbers: the moves shown so far while a replay runs, else the last turn when it had two or more.
func _numbers() -> Dictionary:
	var steps: Array = _again_steps if _again_on else BoardView.last_turn(history)
	var cells: Array = steps.map(func(st: Dictionary) -> int: return st["cell"])
	return {} if cells.size() < 2 else BoardView.numbers_for(cells, _again_shown if _again_on else cells.size())

## True while the status line shows a coach line (the first moves, with no other note).
func coach_showing() -> bool:
	return coach_step < P.COACH.size() and not two_player and not over and not ai_wait \
		and note == "" and to_move == R.INK and Words.chain_line(self) == ""

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		using_keys = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		using_keys = false

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED:
			nudges.scheduler.set_in_session(true)
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and Nudges.available():
				nudges.offer(history, to_move, board, over, two_player, P.name_of(opponent), ReviewBridge.local_day_ordinal() + 2)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the page on top; from the board it leaves the game, which is saved.
			if is_node_ready() and sheet_layer.get_child_count() > 0:
				sheets.close_all()
			else:
				get_tree().quit()

# ── QA hooks: see qa_stage.gd ─────────────────────────────────────────────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)

func qa_play_moves(n: int) -> void:
	QaStage.play_moves(self, n)

func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
