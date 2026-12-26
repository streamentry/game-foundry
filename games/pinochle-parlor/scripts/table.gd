extends RefCounted
## The table: scoreboard plaques, the turned trump card, the baize trick area, the meld
## tray and the player's hand. Presentation only; main.gd owns the rules state and calls
## these setters after every change. Nodes persist between moves so motion can play.

signal card_chosen(card: int)

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")

const NAVY_LIFT := Color("#222D4E")
const NAVY_DEEP := Color("#0F1528")
const BAIZE := Color("#1F5A47")
const BAIZE_EDGE := Color("#0E3026")
const BRASS := Color("#D3AE63")
const BRASS_EDGE := Color("#8A6D32")
const IVORY := Color("#F1E9D6")
const MUTED := Color("#CFC6B0")
const INK := Color("#1A1A24")
const CREAM := Color("#FFFBF1")
const CARD_RED := Color("#B3261E")
const BLUE_SUIT := Color("#1F4E9A")
const GREEN_SUIT := Color("#2B6B3D")
const REVEAL_S := 0.6
const SLOT_RATIO := 1.42
const SUIT_NAMES := ["Clubs", "Diamonds", "Hearts", "Spades"]

var host: Control
var F: Dictionary = {}
var motion = null
var look: Dictionary = {}
var hand_size := Vector2(56, 80)
var slot_size := Vector2(60, 86)
var trump_size := Vector2(52, 74)
var hand_faces: Array = []
var hand_cards: Array = []
var meld_faces: Array = []
var plaques: Array = []
var status_label: Label
var count_line: Label
var count_label: Label
var hand_head: HBoxContainer
var hand_grid: GridContainer
var compact := false  # a short phone: everything needed to play fits without scrolling
var meld_head: Label
var meld_tray: HFlowContainer
var trump_card: CardFace
var trump_name: Label
var stock_label: Label
var baize: PanelContainer
var you_well: Control
var cpu_well: Control
var you_face: CardFace
var cpu_face: CardFace
var reveal_token := 0


func setup(host_node: Control, fonts: Dictionary, anim, four: bool) -> void:
	host = host_node
	F = fonts
	motion = anim
	look = _make_look(four)


static func meld_members(hand: Array, trump: int) -> Array:
	var run := 2
	for r in range(1, 6):
		run = mini(run, R.count_card(hand, trump, r))
	var out: Array = []
	for c in hand:
		var s: int = R.suit(c)
		var r: int = R.rank(c)
		var member: bool = run > 0 and s == trump and r >= 1 and r <= 5
		if r == 2 or r == 3:
			member = member or (R.count_card(hand, s, 2) > 0 and R.count_card(hand, s, 3) > 0)
		if r == 1 or r == 2 or r == 3 or r == 5:
			var all_suits := true
			for t in 4:
				if R.count_card(hand, t, r) == 0:
					all_suits = false
			member = member or all_suits
		if s == 3 and r == 2 and R.count_card(hand, 1, 1) > 0:
			member = true
		if s == 1 and r == 1 and R.count_card(hand, 3, 2) > 0:
			member = true
		if s == trump and r == 0:
			member = true
		if member:
			out.append(c)
	return out


# ── build (once) ────────────────────────────────────────────────────────────
func build_top(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	plaques.append(_plaque(row))
	plaques.append(_plaque(row))


func build_table(parent: Node) -> void:
	baize = PanelContainer.new()
	baize.add_theme_stylebox_override("panel", Look.box(BAIZE, 26, BAIZE_EDGE, 4,
		Color(0, 0, 0, 0.45), 14, Vector2(0, 6), Vector4(14, 12, 14, 14)))
	parent.add_child(baize)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	baize.add_child(v)
	status_label = Look.label(v, "", F.bold, 17, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	count_line = Look.label(v, "", F.ui, 16, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	count_line.visible = false
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	row.add_child(_trump_frame())
	var cpu := _seat(row, "Host")
	cpu_well = cpu[0]
	cpu_face = cpu[1]
	var you := _seat(row, "You")
	you_well = you[0]
	you_face = you[1]


func build_hand(parent: Node) -> void:
	hand_head = HBoxContainer.new()
	parent.add_child(hand_head)
	Look.label(hand_head, "Your hand", F.bold, 17, IVORY)
	count_label = Look.label(hand_head, "", F.bold, 16, MUTED, HORIZONTAL_ALIGNMENT_RIGHT, false)
	meld_head = Look.label(parent, "", F.bold, 16, IVORY)
	meld_tray = HFlowContainer.new()
	meld_tray.add_theme_constant_override("h_separation", 6)
	meld_tray.add_theme_constant_override("v_separation", 6)
	parent.add_child(meld_tray)
	var room := Control.new()  # playable cards rise 10 px; keep them off the labels
	room.custom_minimum_size.y = 2.0
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(room)
	var grid := GridContainer.new()
	hand_grid = grid
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 12)
	parent.add_child(grid)
	for i in 12:
		var f := _new_face()
		f.mouse_filter = Control.MOUSE_FILTER_STOP
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.visible = false
		f.pressed.connect(_on_hand.bind(i))
		grid.add_child(f)
		hand_faces.append(f)


func layout(width: float, height: float = 896.0) -> void:
	compact = height < 780.0
	hand_head.visible = not compact
	trump_name.visible = not compact  # the turned card shows the suit
	hand_grid.add_theme_constant_override("v_separation", 8 if compact else 12)
	# 18 px gutters each side, 8 px the ScrollContainer reserves for its scrollbar, 5 gaps of 6 px.
	var cw := clampf((width - 36.0 - 8.0 - 30.0) / 6.0, 42.0, 64.0)
	hand_size = Vector2(cw, cw * SLOT_RATIO)
	for f in hand_faces:
		f.custom_minimum_size = hand_size
	var sw := clampf(cw * (0.94 if compact else 1.12), 50.0, 84.0)
	slot_size = Vector2(sw, sw * SLOT_RATIO)
	you_well.custom_minimum_size = slot_size
	cpu_well.custom_minimum_size = slot_size
	you_face.custom_minimum_size = slot_size
	cpu_face.custom_minimum_size = slot_size
	var tw := clampf(cw * (0.74 if compact else 0.9), 40.0, 64.0)
	trump_size = Vector2(tw, tw * SLOT_RATIO)
	trump_card.custom_minimum_size = trump_size


# ── state (called after every change) ───────────────────────────────────────
func set_top(turned: int, trump: int, stock_n: int, totals: Array, melds_pts: Array,
		tricks_pts: Array, leader: int) -> void:
	_paint(trump_card, turned)
	trump_name.text = SUIT_NAMES[trump]
	stock_label.text = ("Stock %d" % stock_n) if stock_n > 0 else "Stock empty"
	var names := ["You", "Parlor Host"]
	for p in 2:
		var pl: Dictionary = plaques[p]
		(pl["name"] as Label).text = names[p]
		(pl["score"] as Label).text = str(totals[p])
		(pl["meld"] as Label).text = "Meld %d" % melds_pts[p]
		(pl["tricks"] as Label).text = "Tricks %d" % tricks_pts[p]


func set_trick(you: int, cpu: int, status: String) -> void:
	status_label.text = status
	status_label.visible = status != ""
	_show(you_face, you, false)
	_show(cpu_face, cpu, true)


## The "Still out" counter line on the baize; hidden when text is empty.
func set_count(text: String) -> void:
	count_line.text = text
	count_line.visible = text != ""


func set_hand(cards: Array, legal: Array, playable: bool, meld_set: Array) -> void:
	hand_cards = cards
	count_label.text = "%d cards" % cards.size()
	meld_faces.clear()
	for i in hand_faces.size():
		var f: CardFace = hand_faces[i]
		f.visible = i < cards.size()
		if not f.visible:
			f.lifted = false
			f.dimmed = false
			f.badge = ""
			continue
		var c: int = cards[i]
		_paint(f, c)
		var ok: bool = c in legal
		var meld: bool = c in meld_set
		f.lifted = playable and ok
		f.dimmed = playable and not ok
		f.badge = "Meld" if meld else ""
		if meld:
			meld_faces.append(f)
		var state := ""
		if playable:
			state = "playable" if ok else "not playable"
		elif meld:
			state = "meld card"
		f.accessibility_description = state


func set_melds(lines: Array, total: int, pending: bool) -> void:
	if lines.is_empty():
		meld_head.text = "Your melds · none this deal"
	elif pending:
		meld_head.text = "Your melds · %d points, score once to begin" % total
	else:
		meld_head.text = "Your melds · %d points scored" % total
	# Once scored they are behind the button "Melds this deal".
	meld_head.visible = pending and not compact
	meld_tray.visible = pending
	for ch in meld_tray.get_children():
		meld_tray.remove_child(ch)
		ch.queue_free()
	for line in lines:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", Look.box(BRASS, 10, BRASS_EDGE, 1,
			Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 4, 10, 4)))
		meld_tray.add_child(chip)
		Look.label(chip, String(line), F.bold, 16, INK, HORIZONTAL_ALIGNMENT_LEFT, false)


func sweep_melds() -> void:
	if not meld_faces.is_empty():
		motion.sweep(meld_faces.duplicate(), Color(1.0, 0.9, 0.55))


func sweep_table() -> void:
	motion.sweep([trump_card, you_face, cpu_face], Color(1.0, 0.92, 0.6))


func shake_card(card: int) -> void:
	for i in hand_cards.size():
		if hand_cards[i] == card:
			motion.shake(hand_faces[i], 7.0)


func table_center() -> Vector2:
	return baize.get_global_rect().get_center()


## Floats a "+N" points chip from the baize centre to the winner's plaque, then frees it.
## Returns null (and creates nothing) under reduced motion or for zero points.
func float_points(pts: int, winner: int, layer: Control, reduced: bool) -> Control:
	if reduced or pts <= 0 or layer == null:
		return null
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", Look.box(BRASS, 10, BRASS_EDGE, 1,
		Color(0, 0, 0, 0.35), 6, Vector2(0, 2), Vector4(10, 4, 10, 4)))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := Look.label(chip, "+%d" % pts, F.score, 20, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(chip)
	chip.reset_size()
	var to_layer := layer.get_global_transform().affine_inverse()
	var half := chip.size / 2.0
	var start: Vector2 = to_layer * baize.get_global_rect().get_center() - half
	var plaque: PanelContainer = plaques[winner]["panel"]
	var finish: Vector2 = to_layer * plaque.get_global_rect().get_center() - half
	chip.position = start
	var tw := chip.create_tween()
	tw.set_parallel(true)
	tw.tween_property(chip, "position", finish, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(chip, "modulate:a", 0.0, 0.2).set_delay(0.35)
	tw.chain().tween_callback(chip.queue_free)
	return chip


func set_four_color(on: bool) -> void:
	look = _make_look(on)
	trump_card.look = look
	for f in [trump_card, you_face, cpu_face]:
		var c: int = f.get_meta("card", -1)
		if c >= 0:
			_paint(f, c)
	for f in hand_faces:
		if f.visible:
			_paint(f, int(f.get_meta("card", -1)))


# ── internals ───────────────────────────────────────────────────────────────
func _make_look(four: bool) -> Dictionary:
	return {"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": BLUE_SUIT, "green": GREEN_SUIT,
		"back": Color("#22395F"), "back_ink": BRASS, "edge": Color(0.07, 0.08, 0.14, 0.45),
		"select": BRASS, "font": F.score, "radius": 9, "four_color": four}


func _new_face() -> CardFace:
	var f := CardFace.new()
	f.setup("9", "C", look)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _paint(face: CardFace, card: int) -> void:
	face.rank = R.RANKS[R.rank(card)]
	face.suit = R.SUITS[R.suit(card)]
	face.look = look
	face.set_meta("card", card)
	face.queue_redraw()


func _plaque(parent: Node) -> Dictionary:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(NAVY_LIFT, 14, BRASS, 2,
		Color(0, 0, 0, 0.35), 10, Vector2(0, 4), Vector4(12, 10, 12, 10)))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var name_l := Look.label(v, "You", F.bold, 17, IVORY)
	var score_l := Look.label(v, "0", F.score, 34, IVORY)
	var split := HBoxContainer.new()
	v.add_child(split)
	return {
		"name": name_l,
		"score": score_l,
		"meld": Look.label(split, "Meld 0", F.ui, 16, MUTED, HORIZONTAL_ALIGNMENT_LEFT, false),
		"tricks": Look.label(split, "Tricks 0", F.ui, 16, MUTED, HORIZONTAL_ALIGNMENT_RIGHT, false),
		"panel": p,
	}


func _trump_frame() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(NAVY_DEEP, 14, BRASS, 3,
		Color(0, 0, 0, 0.4), 10, Vector2(0, 4), Vector4(8, 6, 8, 6)))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var head := Look.label(v, "Trump", F.bold, 16, BRASS, HORIZONTAL_ALIGNMENT_CENTER, false)
	head.uppercase = true
	var holder := CenterContainer.new()
	v.add_child(holder)
	trump_card = _new_face()
	holder.add_child(trump_card)
	trump_name = Look.label(v, "Hearts", F.display, 18, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
	stock_label = Look.label(v, "Stock 24", F.ui, 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER, false)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## One seat in the trick area: a placeholder well with a face-up or face-down card.
func _seat(parent: Node, caption: String) -> Array:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 4)
	parent.add_child(col)
	var well := Control.new()
	well.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(well)
	var ring := Panel.new()
	ring.add_theme_stylebox_override("panel", Look.box(Color(0, 0, 0, 0.16), 12, Color(IVORY, 0.4), 2))
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(ring)
	var face := _new_face()
	face.visible = false
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.add_child(face)
	Look.label(col, caption, F.ui, 16, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
	return [well, face]


func _show(face: CardFace, card: int, hidden_first: bool) -> void:
	var shown: int = face.get_meta("card", -1)
	if card < 0:
		if shown >= 0:
			_clear(face)
		return
	if shown == card:
		return
	if face.has_meta("fade"):
		var old: Variant = face.get_meta("fade")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	_paint(face, card)
	face.modulate.a = 1.0
	face.visible = true
	if hidden_first and not motion.reduced_motion:
		_schedule_reveal(face)
	else:
		face.face_down = false
		if not hidden_first:
			motion.pop(face)


## The computer's card shows its back for a beat so its play is watchable.
func _schedule_reveal(face: CardFace) -> void:
	reveal_token += 1
	face.face_down = true
	face.set_meta("token", reveal_token)
	host.get_tree().create_timer(REVEAL_S).timeout.connect(_reveal.bind(face, reveal_token))


func _reveal(face: CardFace, token: int) -> void:
	if not is_instance_valid(face) or int(face.get_meta("token", -1)) != token:
		return
	face.face_down = false
	motion.pop(face)


func _clear(face: CardFace) -> void:
	face.set_meta("card", -1)
	face.set_meta("token", -1)
	if motion.reduced_motion or not host.is_inside_tree():
		face.visible = false
		return
	var tw := host.create_tween()
	face.set_meta("fade", tw)
	tw.tween_property(face, "modulate:a", 0.0, 0.22)
	tw.tween_callback(_finish_clear.bind(face))


func _finish_clear(face: CardFace) -> void:
	if int(face.get_meta("card", -1)) < 0:
		face.visible = false
		face.modulate.a = 1.0


func _on_hand(i: int) -> void:
	if i < hand_cards.size():
		card_chosen.emit(int(hand_cards[i]))
