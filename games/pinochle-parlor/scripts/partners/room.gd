extends Control
## The partners room: you and a partner against two others, with bidding, on one screen.
## Rules live in auction.gd and the computer seats in bot.gd. This file owns the flow, saving
## and the layout; `st` is always a whole state from auction.gd and is replaced, never edited.

const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/partners/auction.gd")
const Bot = preload("res://scripts/partners/bot.gd")
const Words = preload("res://scripts/partners/words.gd")
const Meter = preload("res://scripts/partners/meter.gd")
const Qa = preload("res://scripts/partners/qa.gd")
const Marks = preload("res://scripts/partners/marks.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Sheets = preload("res://scripts/sheets.gd")

const SAVE := "user://partners_v1.json"
const NAVY_LIFT := Color("#222D4E")
const NAVY_DEEP := Color("#0F1528")
const BAIZE := Color("#1F5A47")
const BAIZE_EDGE := Color("#0E3026")
const BRASS := Color("#D3AE63")
const BRASS_EDGE := Color("#8A6D32")
const IVORY := Color("#F1E9D6")
const MUTED := Color("#CFC6B0")
const INK := Color("#1A1A24")
const RED := Color("#B3261E")
const THINK_S := 0.75
const TRICK_S := 1.15
const COMPACT_BELOW := 740.0
const UNDO_MAX := 40

signal hand_finished

var host = null  # main.gd: fonts, motion, sheets, settings
var F: Dictionary = {}
var motion = null
var st: Dictionary = {}
var dealt: Array = []
var stats := {"hands": 0, "games": 0, "won": 0}
var coach := 0
var say := ""  # one short line about what just happened or what a hint suggests
var answer := false  # `say` answers something you did, so it goes before a tip
var why := ""  # the last hint, explained in the "?" sheet
var hint_card := -1
var my_bid := 0
var past: Array = []
var token := 0
var instant := false  # tests and captures: the computer seats play at once
var rng := RandomNumberGenerator.new()

var column: VBoxContainer
var board_label: Label
var help_btn: Button
var meter: Meter
var score_labels: Array = []
var baize: PanelContainer
var felt: Control
var seats: Array = []
var trick_faces: Array = []
var centre: VBoxContainer
var high_label: Label
var bid_box: VBoxContainer
var bid_btn: Button
var less_btn: Button
var more_btn: Button
var pass_btn: Button
var suit_row: HBoxContainer
var suit_btns: Array = []
var meld_box: VBoxContainer
var trump_mark: Control
var status: Label
var hand_box: Control
var faces: Array = []
var main_btn: Button
var hint_btn: Button
var undo_btn: Button


func setup(main_scene: Control, fonts: Dictionary, anim) -> void:
	host = main_scene
	F = fonts
	motion = anim
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_layout)


## Shows the saved game, or deals the first hand.
func open() -> void:
	if st.is_empty() and not _load():
		new_game()
		return
	_layout()
	render()
	_go_on()


func close_room() -> void:
	token += 1


# ── saving ──────────────────────────────────────────────────────────────────
func persist() -> void:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Partners save failed: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify({"version": 1, "state": A.to_save(st, dealt), "stats": stats, "coach": coach}))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE))
	if err != OK:
		push_warning("Partners save failed: %s" % err)


func _load() -> bool:
	if not FileAccess.file_exists(SAVE):
		return false
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return false
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not v is Dictionary or v.get("version") != 1:
		return false
	if v.get("stats") is Dictionary:
		for k in stats:
			stats[k] = _whole(v["stats"].get(k), 1000000)
	coach = _whole(v.get("coach"), Words.COACH.size())
	var got := A.restore(v.get("state"))
	if got.is_empty():
		return false
	st = got
	var raw: Variant = v["state"].get("dealt")
	dealt = _whole_hands(raw) if raw is Array and raw.size() == 4 else st["hands"].duplicate(true)
	return true


static func _whole(v: Variant, top: int) -> int:
	return clampi(int(v), 0, top) if (v is int or v is float) and is_finite(v) else 0


static func _whole_hands(raw: Array) -> Array:
	return raw.map(func(h: Variant) -> Array:
		return h.map(func(c: Variant) -> int: return int(c)) if h is Array else [])


# ── flow ────────────────────────────────────────────────────────────────────
func new_game() -> void:
	_start(A.new_game(rng.randi_range(0, 3), rng))


## True when starting again would throw away points or a hand under way.
func in_progress() -> bool:
	if st.is_empty() or (st["phase"] == "over" and int(st["result"]["winner"]) >= 0):
		return false
	return int(st["hand_no"]) > 1 or int(st["bids"][0]) >= 0 or st["phase"] != "bid"


func next_hand() -> void:
	host.sheets.close()
	if st["phase"] != "over":
		return
	if int(st["result"]["winner"]) >= 0:
		new_game()
	else:
		_start(A.deal(st, rng))


func _start(fresh: Dictionary) -> void:
	token += 1
	st = fresh
	dealt = st["hands"].duplicate(true)
	past = []
	say = ""
	answer = false
	why = ""
	hint_card = -1
	my_bid = 0
	persist()
	_layout()
	render()
	_go_on()


## Takes the next state, saves it, shows it and lets the computer seats go on.
func _take(new_state: Dictionary) -> void:
	answer = false
	st = new_state
	persist()
	if st["phase"] == "over":
		_end_hand()
		return
	render()
	_go_on()


func _go_on() -> void:
	token += 1
	if not _computer_to_move():
		return
	if instant:
		while _computer_to_move():
			_computer()
		persist()
		if st["phase"] == "over":
			_end_hand()
		else:
			render()
		return
	var wait := TRICK_S if st["phase"] == "play" and st["trick"].is_empty() and not st["last"].is_empty() else THINK_S
	get_tree().create_timer(wait).timeout.connect(_computer_if.bind(token))


func _computer_to_move() -> bool:
	return not st.is_empty() and st["phase"] in ["bid", "trump", "play"] and int(st["turn"]) != 0


func _computer_if(mine: int) -> void:
	if mine != token or not is_inside_tree() or not _computer_to_move():
		return
	var before := st
	_computer()
	if st["phase"] == "play" and before["phase"] == "play":
		_after_card(before)
	_take(st)


func _computer() -> void:
	var t: int = st["turn"]
	var hand: Array = st["hands"][t]
	match st["phase"]:
		"bid":
			var n := Bot.choose_bid(hand, t, st)
			st = A.bid(st, t, n)
			say = Words.called(t, n)
			if st["phase"] == "trump":
				say = Words.won_bid(st)
		"trump":
			st = A.name_trump(st, t, Bot.choose_trump(hand))
			say = Words.named(st)
		"play":
			st = A.play(st, t, Bot.choose_card(hand, t, st)["card"])
			say = Words.trick_won(st["last"]) if st["trick"].is_empty() else ""


func _remember() -> void:
	why = ""
	past.append({"st": st, "say": say})
	if past.size() > UNDO_MAX:
		past.pop_front()
	hint_card = -1


## Takes back your last call or card, and everything the computer did after it.
func undo() -> void:
	if past.is_empty() or st["phase"] == "over":
		return
	var back: Dictionary = past.pop_back()
	token += 1
	st = back["st"]
	say = back["say"]
	why = ""
	hint_card = -1
	answer = false
	my_bid = 0
	persist()
	render()


func call_bid(amount: int) -> void:
	if st["phase"] != "bid" or int(st["turn"]) != 0 or (amount > 0 and not A.can_bid(st, 0, amount)):
		return
	_remember()
	_coach_done(0)
	my_bid = 0
	var after := A.bid(st, 0, amount)
	say = Words.called(0, amount)
	if after["phase"] == "trump":
		say = Words.won_bid(after)
	_take(after)


func step_bid(by: int) -> void:
	if st["phase"] != "bid" or int(st["turn"]) != 0:
		return
	my_bid = clampi(_shown_bid() + by, A.least_bid(st), A.MAX_BID)
	render()


func _shown_bid() -> int:
	return clampi(maxi(my_bid, A.least_bid(st)), A.least_bid(st), A.MAX_BID)


func call_trump(suit: int) -> void:
	if st["phase"] != "trump" or int(st["turn"]) != 0:
		return
	_remember()
	_coach_done(0)
	var after := A.name_trump(st, 0, suit)
	say = Words.named(after)
	_take(after)
	motion.sweep(faces.filter(func(f: Control) -> bool: return f.visible and f.badge != ""), Color(1.0, 0.9, 0.55))


func begin_play() -> void:
	if st["phase"] != "meld":
		return
	_coach_done(1)
	say = ""
	_take(A.start_play(st))


func _on_main() -> void:
	if st["phase"] == "over":
		show_result()
	else:
		begin_play()


func tap_card(i: int) -> void:
	var hand: Array = st["hands"][0]
	if i >= hand.size() or st["phase"] == "over":
		return
	var c: int = hand[i]
	if st["phase"] != "play" or int(st["turn"]) != 0:
		say = Words.not_yet(st)
		answer = true
		motion.shake(faces[i])
		render()
		return
	var legal := A.legal(hand, st["trick"], st["trump"])
	if not c in legal:
		say = Words.refuse(st, legal)
		answer = true
		motion.shake(faces[i])
		render()
		return
	_remember()
	_coach_done(2)
	say = ""
	var before := st
	st = A.play(st, 0, c)
	_after_card(before)
	_take(st)


## Sound and motion for the card just played; a finished trick names its winner.
func _after_card(before: Dictionary) -> void:
	if st["trick"].is_empty():
		var last: Dictionary = st["last"]
		say = Words.trick_won(last)
		motion.pop(trick_faces[last["winner"]])
		if A.side(last["winner"]) == 0 and not host.reduced_motion:
			motion.pulse(meter)
	else:
		motion.pop(trick_faces[before["turn"]])


func hint() -> void:
	if int(st.get("turn", 1)) != 0:
		return
	answer = true
	match st["phase"]:
		"bid":
			var v := Bot.value(st["hands"][0])
			var n := Bot.choose_bid(st["hands"][0], 0, st)
			say = Words.bid_hint(n)
			why = Words.bid_why(v, n, st)
			my_bid = n if n > 0 else 0
		"trump":
			var v := Bot.value(st["hands"][0])
			say = "Try %s." % A.SUIT_WORD[v["suit"]]
			why = Words.bid_why(v, int(st["high"]), st)
		"play":
			var pick := Bot.choose_card(st["hands"][0], 0, st)
			hint_card = pick["card"]
			say = "Try the %s." % Words.card(hint_card)
			why = Words.card_why(pick)
			for i in st["hands"][0].size():
				if st["hands"][0][i] == hint_card:
					motion.sweep([faces[i]], Color(1.0, 0.9, 0.55))
		_:
			return
	render()


func replay_tips() -> void:
	coach = 0
	answer = false
	say = ""
	persist()
	render()


func _coach_done(step: int) -> void:
	if coach == step:
		coach += 1


func _end_hand() -> void:
	token += 1
	past = []
	var res: Dictionary = st["result"]
	if not st.get("counted", false):
		st = st.merged({"counted": true})
		stats = {"hands": stats["hands"] + 1, "games": stats["games"] + int(int(res["winner"]) >= 0),
			"won": stats["won"] + int(int(res["winner"]) == 0)}
	persist()
	render()
	hand_finished.emit()
	if instant or host.reduced_motion:
		_result_if(token)
	else:
		get_tree().create_timer(0.9).timeout.connect(_result_if.bind(token))


func _result_if(mine: int) -> void:
	# Never over an open sheet: the Result button is there when it closes.
	if mine == token and is_visible_in_tree() and st["phase"] == "over" and host.sheet_layer.get_child_count() == 0:
		show_result()


func show_result() -> void:
	var res: Dictionary = st["result"]
	var won: bool = int(res["winner"]) == 0
	if won:
		motion.celebrate(host.fx_layer, baize.get_global_rect().get_center(), [BRASS, Color("#FFFBF1"), BAIZE])
	host.sheets.partners_result(st, stats, next_hand)


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var frame := MarginContainer.new()
	frame.name = "RoomFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side_name in ["left", "right"]:
		frame.add_theme_constant_override("margin_" + side_name, 12)
	frame.add_theme_constant_override("margin_top", 8)
	frame.add_theme_constant_override("margin_bottom", 10)
	add_child(frame)
	SafeArea.attach(frame)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.add_child(column)
	_build_header()
	_build_score()
	_build_table()
	status = Look.label(column, "", F["bold"], 18, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	status.name = "StatusLine"
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hand_box = Control.new()
	column.add_child(hand_box)
	for i in A.HAND:
		var f := _face()
		f.mouse_filter = Control.MOUSE_FILTER_STOP
		f.pressed.connect(tap_card.bind(i))
		hand_box.add_child(f)
		faces.append(f)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	undo_btn = Sheets.key_button(row, "Undo", undo, false, F["bold"], motion)
	hint_btn = Sheets.key_button(row, "Hint", hint, false, F["bold"], motion)
	main_btn = Sheets.key_button(row, "Play", _on_main, true, F["bold"], motion)


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	Look.label(names, "Pinochle Parlor", F["display"], 23, IVORY)
	board_label = Look.label(names, "", F["ui"], 16, MUTED)
	help_btn = Sheets.round_button(row, "Help", "?", host.open_help, F["bold"], motion)
	Sheets.round_button(row, "Menu", "", host._open_menu, F["bold"], motion)


func _build_score() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(NAVY_LIFT, 14, BRASS, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 6, 12, 8)))
	column.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	for s in 2:
		var l := Look.label(row, "", F["score"], 22, IVORY, HORIZONTAL_ALIGNMENT_LEFT if s == 0 else HORIZONTAL_ALIGNMENT_RIGHT, false)
		score_labels.append(l)
	meter = Meter.new()
	meter.setup(F["bold"])
	v.add_child(meter)


func _build_table() -> void:
	baize = PanelContainer.new()
	baize.size_flags_vertical = Control.SIZE_EXPAND_FILL
	baize.add_theme_stylebox_override("panel", Look.box(BAIZE, 24, BAIZE_EDGE, 4, Color(0, 0, 0, 0.4), 10, Vector2(0, 4), Vector4(8, 8, 8, 8)))
	column.add_child(baize)
	felt = Control.new()
	felt.resized.connect(_place)
	baize.add_child(felt)
	for s in 4:
		var f := _face()
		f.visible = false
		felt.add_child(f)
		trick_faces.append(f)
	for s in 4:
		seats.append(_seat(s))
	trump_mark = Marks.make("suit", 40, INK)
	trump_mark.visible = false
	felt.add_child(trump_mark)
	centre = VBoxContainer.new()
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", 8)
	felt.add_child(centre)
	high_label = Look.label(centre, "", F["score"], 34, BRASS, HORIZONTAL_ALIGNMENT_CENTER, false)
	_build_bidding()
	_build_suits()
	meld_box = VBoxContainer.new()
	meld_box.add_theme_constant_override("separation", 2)
	centre.add_child(meld_box)


func _seat(s: int) -> Dictionary:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	felt.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	p.add_child(v)
	var name_l := Look.label(v, Words.SEAT[s], F["bold"], 16, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
	var note_l := Look.label(v, "", F["ui"], 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)
	return {"box": p, "name": name_l, "note": note_l}


func _build_bidding() -> void:
	bid_box = VBoxContainer.new()
	bid_box.add_theme_constant_override("separation", 8)
	centre.add_child(bid_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bid_box.add_child(row)
	less_btn = Sheets.key_button(row, "−", step_bid.bind(-A.STEP), false, F["bold"], motion)
	less_btn.accessibility_name = "Bid 10 less"
	bid_btn = Sheets.key_button(row, "Bid 200", func() -> void: call_bid(_shown_bid()), true, F["bold"], motion)
	more_btn = Sheets.key_button(row, "+", step_bid.bind(A.STEP), false, F["bold"], motion)
	more_btn.accessibility_name = "Bid 10 more"
	for b in [less_btn, more_btn]:
		b.custom_minimum_size.x = 52
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bid_btn.custom_minimum_size.x = 112
	pass_btn = Sheets.key_button(bid_box, "Pass", func() -> void: call_bid(0), false, F["bold"], motion)


func _build_suits() -> void:
	suit_row = HBoxContainer.new()
	suit_row.add_theme_constant_override("separation", 8)
	centre.add_child(suit_row)
	for s in [3, 2, 0, 1]:
		var b := Sheets.key_button(suit_row, "", call_trump.bind(s), false, F["bold"], motion)
		b.custom_minimum_size = Vector2(62, 88)
		b.accessibility_name = A.SUIT_WORD[s].capitalize()
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var m := Marks.make("suit", 40, suit_ink(s), R.SUITS[s])
		v.add_child(m)
		var l := Look.label(v, "", F["bold"], 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
		suit_btns.append({"suit": s, "button": b, "mark": m, "note": l})


func suit_ink(s: int) -> Color:
	if host.four_color:
		return [Color("#2B6B3D"), Color("#1F4E9A"), RED, INK][s]
	return RED if s in [1, 2] else INK


func _face() -> CardFace:
	var f := CardFace.new()
	f.setup("9", "C", host.table.look)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _paint(f: CardFace, c: int) -> void:
	f.rank = R.RANKS[R.rank(c)]
	f.suit = R.SUITS[R.suit(c)]
	f.look = host.table.look
	f._update_name()
	f.queue_redraw()


func compact() -> bool:
	return size.y < COMPACT_BELOW


## Two overlapping rows of six, as large as the phone allows.
func _layout() -> void:
	if column == null or size.x < 10.0:
		return
	var w := minf(size.x - 24.0, 560.0)
	column.custom_minimum_size.x = w
	var cw := minf((w - 5.0 * 5.0) / 6.0, 62.0 if not compact() else 54.0)
	var ch := cw * 1.42
	var row_step := ch + 12.0 if not compact() else ch * 0.80
	for i in faces.size():
		faces[i].custom_minimum_size = Vector2(cw, ch)
		faces[i].size = Vector2(cw, ch)
		faces[i].position = Vector2(_card_x(i, faces.size()), 12.0 + (i / 6) * row_step)
	hand_box.custom_minimum_size = Vector2(w, 12.0 + row_step + ch + 2.0)
	status.custom_minimum_size.y = 26.0 if compact() else 48.0
	baize.custom_minimum_size.y = 220.0 if compact() else 280.0
	_place()


## Rows are centred, so a short hand stays in the middle of the screen.
func _card_x(i: int, count: int) -> float:
	var in_row := mini(6, count - (i / 6) * 6)
	var step: float = faces[0].size.x + 5.0
	return (column.custom_minimum_size.x - (step * in_row - 5.0)) * 0.5 + (i % 6) * step


func _trick_card() -> Vector2:
	var h := clampf((felt.size.y - 50.0) * 0.42, 64.0, 132.0)
	return Vector2(h / 1.42, h)


func _place() -> void:
	if seats.size() < 4 or centre == null:
		return
	var a := felt.size
	var t := _trick_card()
	var mid := Vector2(a.x * 0.5, 50.0 + (a.y - 50.0) * 0.5)
	var gap := 4.0
	var spots := [Vector2(-t.x * 0.5, gap * 0.5), Vector2(-t.x * 1.5 - gap * 2.0, -t.y * 0.5),
		Vector2(-t.x * 0.5, -t.y - gap * 0.5), Vector2(t.x * 0.5 + gap * 2.0, -t.y * 0.5)]
	for s in 4:
		trick_faces[s].custom_minimum_size = t
		trick_faces[s].size = t
		trick_faces[s].position = mid + spots[s]
	for s in 4:
		var box: Control = seats[s]["box"]
		box.size = box.get_combined_minimum_size()
		match s:
			1: box.position = Vector2(0, 0)
			2: box.position = Vector2((a.x - box.size.x) * 0.5, 0)
			3: box.position = Vector2(a.x - box.size.x, 0)
	trump_mark.position = Vector2(4, a.y - 44)
	trump_mark.size = Vector2(40, 40)
	centre.position = Vector2(0, 50)
	centre.size = Vector2(a.x, a.y - 50)


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if st.is_empty() or column == null:
		return
	var phase: String = st["phase"]
	var mine: bool = int(st["turn"]) == 0
	board_label.text = "Hand %d · to %s" % [st["hand_no"], "1,000"]
	for s in 2:
		score_labels[s].text = "%s %d" % [["We", "They"][s], st["score"][s]]
	meter.show_state(st)
	_render_seats()
	_render_trick()
	_render_centre(phase, mine)
	_render_hand(phase, mine)
	status.text = _status()
	main_btn.visible = phase in ["meld", "over"]
	main_btn.text = "Play" if phase == "meld" else "Result"
	hint_btn.visible = not main_btn.visible
	hint_btn.disabled = not mine
	undo_btn.disabled = past.is_empty() or phase == "over"
	_place()


func _status() -> String:
	if say != "" and answer:
		return say
	if coach < Words.COACH.size() and (int(st["turn"]) == 0 or st["phase"] == "meld"):
		var line := Words.coach_line(coach, st)
		if line != "":
			return line
	return say if say != "" else Words.status(st)


func _render_seats() -> void:
	for s in 4:
		var on: bool = int(st["turn"]) == s and st["phase"] in ["bid", "trump", "play"]
		var box: PanelContainer = seats[s]["box"]
		box.visible = s != 0
		box.add_theme_stylebox_override("panel", Look.box(NAVY_DEEP, 10, BRASS if on else Color(BRASS, 0.35), 3 if on else 1,
			Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(9, 3, 9, 4)))
		var note := Words.seat_note(st, s)
		seats[s]["note"].text = note
		box.accessibility_name = "%s. %s" % [Words.SEAT_LONG[s], note]


func _render_trick() -> void:
	var cards: Array = st["trick"]
	var who: Array = st["trick_seats"]
	var done := false
	if cards.is_empty() and not st["last"].is_empty() and st["phase"] in ["play", "over"]:
		cards = st["last"]["cards"]
		who = st["last"]["seats"]
		done = true
	for s in 4:
		var at := who.find(s)
		var f: CardFace = trick_faces[s]
		f.visible = at >= 0
		if at < 0:
			continue
		_paint(f, cards[at])
		f.lifted = done and int(st["last"]["winner"]) == s
		f.dimmed = done and not f.lifted
		f.accessibility_description = "%s%s" % [Words.SEAT_LONG[s], ", won the trick" if f.lifted else ""]
	trump_mark.visible = int(st["trump"]) >= 0
	if trump_mark.visible:
		trump_mark.suit = R.SUITS[st["trump"]]
		trump_mark.ink = suit_ink(st["trump"])
		trump_mark.accessibility_name = "Trump is %s" % A.SUIT_WORD[st["trump"]]
		trump_mark.queue_redraw()


func _render_centre(phase: String, mine: bool) -> void:
	high_label.visible = phase in ["bid", "trump"] and int(st["high"]) > 0
	high_label.text = "%s · %d" % [Words.SEAT[maxi(0, int(st["bidder"]))], st["high"]]
	bid_box.visible = phase == "bid" and mine
	suit_row.visible = phase == "trump" and mine
	meld_box.visible = phase == "meld"
	if bid_box.visible:
		bid_btn.text = "Bid %d" % _shown_bid()
		less_btn.disabled = _shown_bid() <= A.least_bid(st)
		more_btn.disabled = _shown_bid() >= A.MAX_BID
	if suit_row.visible:
		for b in suit_btns:
			var pts: int = A.meld(st["hands"][0], b["suit"])["points"]
			b["note"].text = str(pts)
			b["mark"].ink = suit_ink(b["suit"])
			b["mark"].queue_redraw()
			b["button"].accessibility_description = "Meld %d" % pts
	for ch in meld_box.get_children():
		meld_box.remove_child(ch)
		ch.queue_free()
	if meld_box.visible:
		_render_melds()


## Your own melds line by line; the other seats show their totals on their name plates.
func _render_melds() -> void:
	var lines: Array = st["meld_lines"][0]
	if lines.is_empty():
		Look.label(meld_box, "No meld this hand", F["bold"], 18, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
	for line in lines.slice(0, 5):
		Look.label(meld_box, "%s  %d" % [line["text"], line["points"]], F["bold"], 18, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
	if lines.size() > 5:
		Look.label(meld_box, "and %d more" % (lines.size() - 5), F["ui"], 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)


func _render_hand(phase: String, mine: bool) -> void:
	var hand: Array = st["hands"][0]
	var live := phase == "play" and mine
	var legal: Array = A.legal(hand, st["trick"], st["trump"]) if live else []
	var laid: Array = st["meld_cards"][0] if phase == "meld" else []
	for i in faces.size():
		var f: CardFace = faces[i]
		f.visible = i < hand.size()
		f.lifted = false
		f.dimmed = false
		f.badge = ""
		if not f.visible:
			continue
		var c: int = hand[i]
		_paint(f, c)
		f.position.x = _card_x(i, hand.size())
		f.lifted = c == hint_card or c in laid
		f.dimmed = live and not c in legal
		f.badge = "Try" if c == hint_card else ""
		f.accessibility_description = "not playable" if f.dimmed else ("meld card" if c in laid else ("playable" if live else ""))


# ── captures and tests ──────────────────────────────────────────────────────
func qa_play(until: String, tricks: int = 0) -> void:
	Qa.play(self, until, tricks)


func qa_mode(which: String) -> bool:
	return Qa.mode(self, which)
