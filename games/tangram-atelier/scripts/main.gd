## Tangram Atelier: flow, persistence and QA hooks. Geometry lives in rules.gd, drawing in board.gd.
extends Control

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const BoardView = preload("res://scripts/board.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const SAVE := "user://playtest_v1.json"
const COACH_DONE := 3
## Figure 14 (index 13) is the Sailboat, the figure DESIGN.md uses for the mid capture.
const QA_MID_INDEX := 13

var figures: Array = []
var index := 0
var progress: Dictionary = {}
var coach_step := 0
var reduced_motion := false
var selected := -1
var hint_slot := -1
var motion := Motion.new()

var f_display: Font
var f_serif: Font
var f_ui: Font
var f_ui_bold: Font

var page: VBoxContainer
var scroll: ScrollContainer
var board: BoardView
var sheets: SheetsView
var fx_layer: Control
var sheet_layer: Control
var name_label: Label
var caption_label: Label
var coach_card: PanelContainer
var coach_label: Label
var win_card: PanelContainer
var win_title: Label
var win_sub: Label
var hint_btn: Button
var flip_btn: Button
var reset_btn: Button
var prev_btn: Button
var next_btn: Button
var win_next_btn: Button


func _ready() -> void:
	figures = R.figures()
	motion.owner = self
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	board.reduced = reduced_motion
	board.load_figure(current_figure())
	_refresh()
	Display.watch(self)


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 600, {"opsz": 48})
	f_serif = Look.font(P.FONT_DISPLAY, 500, {"opsz": 24})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	if s.is_empty():
		return
	var cur: Variant = s.get("current")
	if _is_int(cur) and int(cur) >= 0 and int(cur) < figures.size():
		index = int(cur)
	var coach: Variant = s.get("coach")
	if _is_int(coach) and int(coach) >= 0 and int(coach) <= COACH_DONE:
		coach_step = int(coach)
	reduced_motion = s.get("reduced_motion", false) == true
	var raw: Variant = s.get("progress")
	if raw is Dictionary:
		for key in raw:
			var clean := _clean_entry(raw[key], _figure_by_id(str(key)))
			if not clean.is_empty():
				progress[str(key)] = clean


func _is_int(v: Variant) -> bool:
	return (v is int or v is float) and v == floor(v)


func _figure_by_id(id: String) -> Dictionary:
	for fig in figures:
		if str(fig["id"]) == id:
			return fig
	return {}


## Returns a clean {pieces, help} entry, or {} if anything in it is out of range.
func _clean_entry(v: Variant, fig: Dictionary) -> Dictionary:
	if fig.is_empty() or not v is Dictionary:
		return {}
	var raw_pieces: Variant = v.get("pieces")
	if not raw_pieces is Array or raw_pieces.size() != 7:
		return {}
	var pieces: Array = []
	var used := {}
	for i in range(7):
		var p: Variant = raw_pieces[i]
		if not p is Dictionary:
			return {}
		var rot: Variant = p.get("rot")
		var flip: Variant = p.get("flip")
		var slot: Variant = p.get("slot")
		if not _is_int(rot) or int(rot) < 0 or int(rot) > 7 or not flip is bool:
			return {}
		if not _is_int(slot) or int(slot) < -1 or int(slot) > 6:
			return {}
		var at: Variant = p.get("at")
		var clean_at: Variant = null
		if at is Array and at.size() == 2 and (at[0] is float or at[0] is int) and (at[1] is float or at[1] is int):
			clean_at = [clampf(float(at[0]), 0.0, 1.0), clampf(float(at[1]), 0.0, 1.0)]
		elif at != null:
			return {}
		if int(slot) >= 0:
			if used.has(int(slot)) or fig["pieces"][int(slot)]["type"] != P.TRAY[i]:
				return {}
			used[int(slot)] = true
		pieces.append({"rot": int(rot), "flip": flip, "slot": int(slot), "at": clean_at})
	var help: Variant = v.get("help")
	if not help is bool:
		return {}
	return {"pieces": pieces, "help": help}


func persist() -> void:
	save_data({"current": index, "coach": coach_step, "reduced_motion": reduced_motion, "progress": progress})


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


## Returns the saved state with numbers as stored by JSON (floats). Empty when absent or unreadable.
func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 262144:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	return v["state"]


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.INDIGO
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.BLACK, 0.07, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	board = BoardView.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.piece_released.connect(drop_piece)
	board.piece_tapped.connect(tap_piece)
	page.add_child(board)
	_build_status()
	_build_actions()
	_build_nav()
	fx_layer = _layer()
	sheet_layer = _layer()
	sheets = SheetsView.new(self)
	sheets.build()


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
	var title := Look.label(head, "Tangram Atelier", f_display, 28, P.CREAM)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.accessibility_name = "Tangram Atelier"
	btn(head, "Menu", _open_menu).custom_minimum_size = Vector2(96, 52)
	name_label = Look.label(page, "", f_serif, 30, P.CREAM)
	caption_label = Look.label(page, "", f_ui, 16, P.HAZE)


func _build_status() -> void:
	coach_card = PanelContainer.new()
	coach_card.add_theme_stylebox_override("panel", Look.box(P.CREAM, 16, P.CREAM.darkened(0.2), 1, P.SHADOW, 6, Vector2(0.0, 3.0), Vector4(16, 10, 16, 10)))
	page.add_child(coach_card)
	coach_label = Look.label(coach_card, "", f_ui_bold, 18, P.NIGHT)
	win_card = PanelContainer.new()
	win_card.add_theme_stylebox_override("panel", Look.box(P.CREAM, 16, P.GOLD_EDGE, 2, P.SHADOW, 8, Vector2(0.0, 4.0), Vector4(16, 12, 16, 12)))
	page.add_child(win_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	win_card.add_child(box)
	win_title = Look.label(box, "", f_serif, 24, P.NIGHT)
	win_sub = Look.label(box, "", f_ui, 17, P.NIGHT)
	win_next_btn = btn(box, "Next figure", next_figure, "primary")


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	hint_btn = btn(row, "Hint", show_hint)
	flip_btn = btn(row, "Flip", flip_selected, "primary")
	reset_btn = btn(row, "Reset pieces", reset_pieces)


func _build_nav() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	prev_btn = btn(row, "Previous", prev_figure)
	btn(row, "Chapters", _open_chapters)
	next_btn = btn(row, "Next", next_figure)


## A plain or primary key with the house look. Motion press feedback is built in.
func btn(parent: Node, text: String, cb: Callable, kind: String = "plain") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(48, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := P.GOLD if kind == "primary" else P.INDIGO_LIFT
	var edge := P.GOLD_EDGE if kind == "primary" else P.HAZE.darkened(0.25)
	var ink := P.INDIGO if kind == "primary" else P.CREAM
	if kind == "dark":
		fill = P.INDIGO
		edge = P.HAZE.darkened(0.4)
	Look.dress(b, {
		"normal": Look.key(fill, 14, edge, 3),
		"hover": Look.key(fill.lightened(0.08), 14, edge, 3),
		"pressed": Look.box(fill.darkened(0.08), 14, edge, 1),
		"disabled": Look.box(P.INDIGO.lightened(0.05), 14, P.HAZE.darkened(0.3), 1),
		"focus": Look.focus_ring(P.CREAM, 14),
		"ink": ink,
		"ink_disabled": P.HAZE.darkened(0.2),
	}, f_ui_bold, 18)
	b.pressed.connect(_pressed.bind(b, cb))
	parent.add_child(b)
	return b


func _pressed(b: Button, cb: Callable) -> void:
	motion.press(b)
	cb.call()


# ── state ───────────────────────────────────────────────────────────────────
func current_figure() -> Dictionary:
	return figures[index]


func _fresh_pieces() -> Array:
	var out: Array = []
	for i in range(7):
		out.append({"rot": 0, "flip": false, "slot": -1, "at": null})
	return out


## The saved entry for the current figure, created on first use.
func entry() -> Dictionary:
	return _entry_for(index)


func _entry_for(i: int) -> Dictionary:
	var id := str(figures[i]["id"])
	if not progress.has(id):
		progress[id] = {"pieces": _fresh_pieces(), "help": false}
	return progress[id]


func figure_done(i: int) -> bool:
	for st in _entry_for(i)["pieces"]:
		if int(st["slot"]) < 0:
			return false
	return true


func is_done() -> bool:
	return figure_done(index)


func _filled_except(skip: int) -> Array:
	var out: Array = []
	var pieces: Array = entry()["pieces"]
	for j in range(7):
		if j != skip and int(pieces[j]["slot"]) >= 0:
			out.append(int(pieces[j]["slot"]))
	return out


func _tray_index_for(t: String, pieces: Array) -> int:
	for i in range(7):
		if P.TRAY[i] == t and int(pieces[i]["slot"]) < 0:
			return i
	return -1


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	board.reduced = on
	persist()


## A piece was let go at `centre` (board pixels). Snap it into a matching slot, or leave it where it fell.
func drop_piece(i: int, centre: Vector2) -> bool:
	var pieces: Array = entry()["pieces"]
	var st: Dictionary = pieces[i]
	if int(st["slot"]) >= 0 or is_done():
		return false
	var was_done := is_done()
	var u: Vector2 = board.to_units(centre)
	var probe := {"type": P.TRAY[i], "rot": int(st["rot"]), "flip": bool(st["flip"]), "x": u.x, "y": u.y}
	var slot := R.snap_slot(current_figure(), _filled_except(i), probe)
	if slot >= 0:
		st["slot"] = slot
		st["at"] = null
		selected = -1
		hint_slot = -1
		coach_step = COACH_DONE
	else:
		st["at"] = board.to_fraction(centre)
		selected = i
		hint_slot = -1
		if coach_step == 0:
			coach_step = 1
	persist()
	var finished := is_done()
	_refresh(finished)
	if slot >= 0:
		motion.pop(board.piece_view(i))
	if finished and not was_done:
		_on_finished()
	return slot >= 0


func _on_finished() -> void:
	Feedback.play("solve", self)
	if not reduced_motion:
		var centre := board.get_global_rect().get_center() - fx_layer.global_position
		motion.celebrate(fx_layer, centre, P.WASHI)


## A tap turns a loose piece by 45 degrees and selects it.
func tap_piece(i: int) -> void:
	var pieces: Array = entry()["pieces"]
	var st: Dictionary = pieces[i]
	if int(st["slot"]) >= 0 or is_done():
		return
	st["rot"] = (int(st["rot"]) + 1) % 8
	selected = i
	hint_slot = -1
	if coach_step == 1:
		coach_step = 2
	Feedback.play("tap", self)
	persist()
	_refresh()
	if not reduced_motion:
		board.piece_view(i).turn_from(-PI / 4.0)


func flip_selected() -> void:
	if not _can_flip():
		return
	var st: Dictionary = entry()["pieces"][selected]
	st["flip"] = not bool(st["flip"])
	hint_slot = -1
	Feedback.play("tap", self)
	persist()
	_refresh()


func _can_flip() -> bool:
	if selected < 0 or selected > 6 or is_done():
		return false
	return P.TRAY[selected] == "PG" and int(entry()["pieces"][selected]["slot"]) < 0


func reset_pieces() -> void:
	if _untouched():
		return
	progress[str(current_figure()["id"])]["pieces"] = _fresh_pieces()
	selected = -1
	hint_slot = -1
	persist()
	_refresh()


func _untouched() -> bool:
	for st in entry()["pieces"]:
		if int(st["rot"]) != 0 or bool(st["flip"]) or int(st["slot"]) >= 0 or st["at"] != null:
			return false
	return true


## Outline one empty slot. Marks the figure as made with help; never fills a slot.
func show_hint() -> void:
	if is_done():
		return
	entry()["help"] = true
	hint_slot = -1
	var filled := _filled_except(-1)
	for k in range(current_figure()["pieces"].size()):
		if not filled.has(k):
			hint_slot = k
			break
	Feedback.play("page", self)
	persist()
	_refresh()


func goto_figure(i: int) -> void:
	index = clampi(i, 0, figures.size() - 1)
	selected = -1
	hint_slot = -1
	board.load_figure(current_figure())
	board.reduced = reduced_motion
	persist()
	_refresh()
	sheets.close()


func next_figure() -> void:
	goto_figure(index + 1)


func prev_figure() -> void:
	goto_figure(index - 1)


func _refresh(fade: bool = false) -> void:
	var fig := current_figure()
	var e := entry()
	var done := is_done()
	board.refresh(e["pieces"], selected, hint_slot, done, fade)
	name_label.text = str(fig["name"])
	caption_label.text = "%s · %d of %d" % [fig["chapter"], index + 1, figures.size()]
	coach_card.visible = coach_step < COACH_DONE and not done
	coach_label.text = P.COACH[mini(coach_step, P.COACH.size() - 1)]
	win_card.visible = done
	win_title.text = "The %s is finished." % str(fig["name"]).to_lower()
	win_sub.text = "Made with help." if bool(e["help"]) else "Made without help."
	flip_btn.visible = _can_flip()
	hint_btn.disabled = done
	reset_btn.disabled = _untouched()
	prev_btn.disabled = index == 0
	next_btn.disabled = index == figures.size() - 1
	win_next_btn.disabled = index == figures.size() - 1


func _open_menu() -> void:
	sheets.open_menu()


func _open_chapters() -> void:
	sheets.open_chapters()


# ── QA hooks (used by tests and tools/qa_shot.gd) ───────────────────────────
func qa_reset(_seed_value: int) -> void:
	progress = {}
	index = 0
	coach_step = 0
	selected = -1
	hint_slot = -1
	board.load_figure(current_figure())


## Places the next `n` pieces using their solution placements, through the real drop path.
func qa_play_moves(n: int) -> void:
	var fig := current_figure()
	var placed := 0
	for k in range(fig["pieces"].size()):
		if placed >= n:
			break
		var sp: Dictionary = fig["pieces"][k]
		var pieces: Array = entry()["pieces"]
		var tray_i := _tray_index_for(str(sp["type"]), pieces)
		if tray_i < 0:
			continue
		var st: Dictionary = pieces[tray_i]
		st["rot"] = int(sp["rot"])
		st["flip"] = bool(sp["flip"])
		if drop_piece(tray_i, board.to_px(Vector2(float(sp["x"]), float(sp["y"])))):
			placed += 1


func qa_mode(mode: String) -> void:
	reduced_motion = true
	motion.reduced_motion = true
	board.reduced = true
	match mode:
		"mid":
			qa_reset(0)
			goto_figure(QA_MID_INDEX)
			qa_play_moves(4)
		"win":
			qa_reset(0)
			goto_figure(0)
			qa_play_moves(7)
		"menu":
			sheets.open_menu()
		"chapter":
			sheets.open_chapters()
		"gallery":
			sheets.open_gallery()
		_:
			pass
