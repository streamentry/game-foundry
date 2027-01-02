## Tangram Atelier: flow, persistence and QA hooks. Geometry lives in rules.gd, drawing in board.gd.
extends Control

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const BoardView = preload("res://scripts/board.gd")
const PieceView = preload("res://scripts/piece_view.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const M = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const FontChain = preload("res://scripts/font_chain.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const SAVE := "user://playtest_v1.json"
## Rises with every store build; the store's review request is made at most once per release.
const RELEASE := 15
## A finished figure has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS := 2.5
const COACH_DONE := 3
## Figure 14 (index 13) is the Sailboat, the figure DESIGN.md uses for the mid capture.
const QA_MID_INDEX := 13
## The first figures keep their guide lines so the controls can be learned on a visible pattern.
const GUIDED_FIGURES := 2
const STUDIES := "Studies"
## Day zero for Today's study; the study changes at local midnight and repeats after the whole series.
const DAY_ZERO := {"year": 2026, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}
## Undo snapshots kept for the current figure. In memory only: never saved, cleared on figure change.
const UNDO_CAP := 40

var figures: Array = []
var index := 0
var progress: Dictionary = {}
var coach_step := 0
var reduced_motion := false
var selected := -1
var hint_slot := -1
var hint_piece := -1
var guides_on := false
var classic_seen := false
var note := ""
var undo_stack: Array = []
## The seal earned by the drop that finished the current figure, shown on the win card; 0 when none.
var last_seal := 0
## The chosen language; "" follows the phone.
var lang := ""
var motion := Motion.new()
var review := ReviewBridge.new()
var _review_rest := Timer.new()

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
var undo_btn: Button
var help_btn: Button
var menu_btn: Button
var piece_row: HFlowContainer
var turn_back_btn: Button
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
	# Language is applied before any control is built. Every string is translated explicitly
	# (I18n.t), so the scene itself must not translate text a second time.
	I18n.apply(lang)
	_font_fallbacks()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	motion.reduced_motion = reduced_motion
	_build()
	get_viewport().size_changed.connect(func() -> void: _fit_board.call_deferred())
	board.reduced = reduced_motion
	board.load_figure(current_figure())
	_refresh()
	Display.watch(self)
	review.load_state()
	_review_rest.one_shot = true
	_review_rest.wait_time = REVIEW_REST_SECONDS
	_review_rest.timeout.connect(_ask_for_review)
	add_child(_review_rest)


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 600, {"opsz": 48})
	f_serif = Look.font(P.FONT_DISPLAY, 500, {"opsz": 24})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)


## Explicit fallbacks on every game font, ordered for the current language.
func _font_fallbacks() -> void:
	FontChain.apply(f_display, f_serif, f_ui, f_ui_bold)


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	if s.is_empty():
		return
	var cur: Variant = s.get("current")
	if _is_int(cur) and int(cur) >= 0 and int(cur) < figures.size():
		index = int(cur)
	var cur_id: Variant = s.get("current_id")
	if cur_id is String:
		var at := _index_of(cur_id)
		if at >= 0:
			index = at
	guides_on = s.get("guides", false) == true
	classic_seen = s.get("classic_seen", false) == true
	var coach: Variant = s.get("coach")
	if _is_int(coach) and int(coach) >= 0 and int(coach) <= COACH_DONE:
		coach_step = int(coach)
	reduced_motion = s.get("reduced_motion", false) == true
	lang = _saved_lang(s.get("lang"))
	var raw: Variant = s.get("progress")
	if raw is Dictionary:
		for key in raw:
			var clean := _clean_entry(raw[key], _figure_by_id(str(key)))
			if not clean.is_empty():
				progress[str(key)] = clean


## Optional key: the chosen language. "" (follow the phone) is the default; anything that is not
## a supported or loaded locale reads as "".
func _saved_lang(raw: Variant) -> String:
	if not (raw is String):
		return ""
	var code: String = raw
	if code == "" or code in I18n.LANGS or TranslationServer.get_loaded_locales().has(code):
		return code
	return ""


func _is_int(v: Variant) -> bool:
	return (v is int or v is float) and v == floor(v)


func _index_of(id: String) -> int:
	for i in range(figures.size()):
		if str(figures[i]["id"]) == id:
			return i
	return -1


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
		var fit: Variant = p.get("fit")
		var clean_fit: Variant = null
		if fit is Array and fit.size() == 2 and (fit[0] is float or fit[0] is int) and (fit[1] is float or fit[1] is int):
			if int(slot) >= 0 or not is_finite(float(fit[0])) or not is_finite(float(fit[1])):
				return {}
			clean_fit = [float(fit[0]), float(fit[1])]
		elif fit != null:
			return {}
		pieces.append({"rot": int(rot), "flip": flip, "slot": int(slot), "at": clean_at, "fit": clean_fit})
	if not _fits_hold(fig, pieces):
		return {}
	var help: Variant = v.get("help")
	if not help is bool:
		return {}
	return {"pieces": pieces, "help": help}


## Saved free placements must still sit inside the silhouette without overlapping anything.
func _fits_hold(fig: Dictionary, pieces: Array) -> bool:
	var polys: Array = []
	for i in range(7):
		var poly := _poly_of(fig, i, pieces[i])
		if poly.is_empty():
			continue
		if pieces[i]["fit"] != null and not R.inside_silhouette(fig, poly):
			return false
		for other in polys:
			if R.overlaps(poly, other):
				return false
		polys.append(poly)
	return true


## Polygon of piece `i` on the card, or empty when it is not placed.
func _poly_of(fig: Dictionary, i: int, st: Dictionary) -> PackedVector2Array:
	if int(st["slot"]) >= 0:
		return R.vertices(fig["pieces"][int(st["slot"])])
	if st.get("fit") is Array:
		var f: Array = st["fit"]
		return R.vertices({"type": P.TRAY[i], "rot": int(st["rot"]), "flip": bool(st["flip"]), "x": float(f[0]), "y": float(f[1])})
	return PackedVector2Array()


func persist() -> void:
	save_data({"current": index, "current_id": str(figures[index]["id"]), "coach": coach_step,
		"reduced_motion": reduced_motion, "guides": guides_on, "classic_seen": classic_seen, "progress": progress,
		"lang": lang})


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


# ── language ────────────────────────────────────────────────────────────────
## Saves and applies a language ("" follows the phone). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_font_fallbacks()
	persist()


## Rebuilds the screen in the current language: every control is made again from the table.
## The game itself (figure, pieces, undo, hint) is untouched; the card and hint text are shown again.
func relocalize() -> void:
	for c in get_children():
		if c == _review_rest:
			continue
		remove_child(c)
		c.queue_free()
	_build()
	board.load_figure(current_figure())
	board.reduced = reduced_motion
	_refresh()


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
	# The scroll bar stays on the right in every language, so the board keeps its place;
	# the page inside still follows the language's own direction.
	scroll.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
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
	# The figure's name leads the header (the app's own name is on the icon and the launch screen),
	# so a small phone keeps a full row for the card.
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(names)
	name_label = Look.label(names, "", f_serif, 28, P.CREAM)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_label = Look.label(names, "", f_ui, 16, P.HAZE)
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_btn = _help_button(head)
	menu_btn = btn(head, I18n.t("Menu"), _open_menu)
	menu_btn.custom_minimum_size = Vector2(96, 52)
	menu_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_whole_words(menu_btn)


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
	win_next_btn = btn(box, I18n.t("Next figure"), next_unmade_figure, "primary")


func _build_actions() -> void:
	var row := _key_row()
	undo_btn = btn(row, I18n.t("Undo"), undo)
	undo_btn.accessibility_name = I18n.t("Undo")
	hint_btn = btn(row, I18n.t("Hint"), show_hint)
	reset_btn = btn(row, I18n.t("Reset pieces"), reset_pieces)
	piece_row = _key_row()
	turn_back_btn = btn(piece_row, I18n.t("Turn back"), turn_back_selected)
	flip_btn = btn(piece_row, I18n.t("Flip"), flip_selected, "primary")
	for b in [undo_btn, hint_btn, reset_btn, turn_back_btn, flip_btn]:
		_whole_words(b)


## A row of keys that share the width. Each key keeps its words whole; when a language's
## words are too long for one line, the last keys move to a second line instead of breaking.
func _key_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	page.add_child(row)
	return row


func _whole_words(b: Button) -> void:
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.clip_text = false


func _build_nav() -> void:
	var row := _key_row()
	prev_btn = btn(row, I18n.t("Previous"), prev_figure)
	var chapters_btn := btn(row, I18n.t("Chapters"), _open_chapters)
	next_btn = btn(row, I18n.t("Next"), next_figure)
	for b in [prev_btn, chapters_btn, next_btn]:
		_whole_words(b)


## A plain or primary key with the house look. Motion press feedback is built in.
## `text` is already translated by the caller.
func btn(parent: Node, text: String, cb: Callable, kind: String = "plain") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(48, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Long words in some languages wrap inside the key instead of pushing the row off the screen.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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


## The round "?" in the header. Opens the help sheet; its accessibility name is Help.
func _help_button(parent: Node) -> Button:
	var b := Button.new()
	b.text = I18n.t("?")
	b.accessibility_name = I18n.t("Help")
	b.tooltip_text = I18n.t("Help")
	b.custom_minimum_size = Vector2(52, 52)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := P.INDIGO_LIFT
	var edge := P.HAZE.darkened(0.25)
	Look.dress(b, {
		"normal": Look.key(fill, 26, edge, 3),
		"hover": Look.key(fill.lightened(0.08), 26, edge, 3),
		"pressed": Look.box(fill.darkened(0.08), 26, edge, 1),
		"disabled": Look.box(P.INDIGO.lightened(0.05), 26, P.HAZE.darkened(0.3), 1),
		"focus": Look.focus_ring(P.CREAM, 26),
		"ink": P.CREAM,
		"ink_disabled": P.HAZE.darkened(0.2),
	}, f_ui_bold, 24)
	b.pressed.connect(_pressed.bind(b, _open_help))
	parent.add_child(b)
	return b


func _open_help() -> void:
	sheets.open_help()


## One plain sentence on the last hint, for "Why?" on the help sheet.
func hint_reason() -> String:
	if hint_slot < 0:
		return I18n.t("No hint used yet.")
	var kind := I18n.in_sentence(PieceView.type_name(str(current_figure()["pieces"][hint_slot]["type"])))
	var text := I18n.t("The outline shows where the %s sits in one way to make this figure, in a place your pieces leave open.") % kind
	if hint_piece >= 0:
		text += " " + I18n.t("The marked piece is that %s; turn it to match.") % kind
	return text


# ── state ───────────────────────────────────────────────────────────────────
func current_figure() -> Dictionary:
	return figures[index]


## A figure's name in the current language. A study is "Study N", with its number kept.
func fig_name(fig: Dictionary) -> String:
	if fig["chapter"] == STUDIES:
		return I18n.t("Study %d") % study_no(fig)
	return I18n.t(str(fig["name"]))


## The number of a study, from its name "Study N".
func study_no(fig: Dictionary) -> int:
	return str(fig["name"]).trim_prefix("Study ").to_int()


func _fresh_pieces() -> Array:
	var out: Array = []
	for i in range(7):
		out.append({"rot": 0, "flip": false, "slot": -1, "at": null, "fit": null})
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
	if not progress.has(str(figures[i]["id"])):
		return false
	for st in _entry_for(i)["pieces"]:
		if not is_placed(st):
			return false
	return true


func is_placed(st: Dictionary) -> bool:
	return int(st["slot"]) >= 0 or st.get("fit") is Array


## Guide lines show the hidden arrangement: always on the first figures, elsewhere only by choice.
func guides_shown() -> bool:
	return guides_on or index < GUIDED_FIGURES


func made_count() -> int:
	var n := 0
	for i in range(figures.size()):
		if figure_done(i):
			n += 1
	return n


func _chapter_counts(ch: String) -> Vector2i:
	var made := 0
	var total := 0
	for i in range(figures.size()):
		if figures[i]["chapter"] == ch:
			total += 1
			if figure_done(i):
				made += 1
	return Vector2i(made, total)


## Index of today's study: one per local day, cycling through the Studies chapter.
func todays_study() -> int:
	var studies: Array = []
	for i in range(figures.size()):
		if figures[i]["chapter"] == STUDIES:
			studies.append(i)
	if studies.is_empty():
		return index
	var today := Time.get_date_dict_from_system()
	var t0 := Time.get_unix_time_from_datetime_dict(DAY_ZERO)
	var t1 := Time.get_unix_time_from_datetime_dict({"year": today["year"], "month": today["month"], "day": today["day"], "hour": 0, "minute": 0, "second": 0})
	var day := int(floor(float(t1 - t0) / 86400.0))
	return studies[posmod(day, studies.size())]


func goto_today() -> void:
	goto_figure(todays_study())


func is_done() -> bool:
	return figure_done(index)


func _filled_except(skip: int) -> Array:
	var out: Array = []
	var pieces: Array = entry()["pieces"]
	for j in range(7):
		if j != skip and int(pieces[j]["slot"]) >= 0:
			out.append(int(pieces[j]["slot"]))
	return out


func _placed_polys(skip: int) -> Array:
	var out: Array = []
	var pieces: Array = entry()["pieces"]
	for j in range(7):
		if j == skip:
			continue
		var poly := _poly_of(current_figure(), j, pieces[j])
		if not poly.is_empty():
			out.append(poly)
	return out


func set_guides(on: bool) -> void:
	guides_on = on
	persist()
	_refresh()


func _tray_index_for(t: String, pieces: Array) -> int:
	for i in range(7):
		if P.TRAY[i] == t and not is_placed(pieces[i]):
			return i
	return -1


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	board.reduced = on
	persist()


## A piece was let go at `centre` (board pixels). It settles if it fits anywhere inside the silhouette
## without covering another piece; otherwise it stays where it fell. Placed pieces can be lifted off again.
func drop_piece(i: int, centre: Vector2) -> bool:
	if is_done():
		return false
	_push_undo()
	var before := made_count()
	var pieces: Array = entry()["pieces"]
	var st: Dictionary = pieces[i]
	st["slot"] = -1
	st["fit"] = null
	var u: Vector2 = board.to_units(centre)
	var probe := {"type": P.TRAY[i], "rot": int(st["rot"]), "flip": bool(st["flip"]), "x": u.x, "y": u.y}
	var r := R.fit_piece(current_figure(), _placed_polys(i), _filled_except(i), probe)
	var settled := not r.is_empty()
	note = ""
	if r.has("slot"):
		st["slot"] = int(r["slot"])
	elif r.has("fit"):
		st["fit"] = [r["fit"].x, r["fit"].y]
	if settled:
		st["at"] = null
		selected = -1
		_clear_hints()
		coach_step = COACH_DONE
		if not guides_shown():
			classic_seen = true
	else:
		st["at"] = board.to_fraction(centre)
		selected = i
		_clear_hints()
		if coach_step == 0:
			coach_step = 1
	persist()
	var finished := is_done()
	if finished:
		last_seal = M.new_seal(before, made_count())
	_refresh(finished)
	if settled:
		motion.pop(board.piece_view(i))
		if not finished:
			Feedback.play("place", self)
	if finished:
		_on_finished()
		_round_finished()
	return settled


func _on_finished() -> void:
	Feedback.play("solve", self)
	if reduced_motion:
		return
	var centre := board.get_global_rect().get_center() - fx_layer.global_position
	motion.celebrate(fx_layer, centre, P.WASHI)
	motion.pulse(board, 0.025)
	# A ripple through the seven pieces as the seams close: each settles in turn.
	for k in range(7):
		var t := create_tween()
		t.tween_interval(0.05 * k)
		t.tween_callback(motion.pop.bind(board.piece_view(k), 0.7))


## Every finished figure counts. Only counts and days are kept, on the device.
func _round_finished() -> void:
	review.record_completion(review.completions() + 1)
	_review_rest.start()


## A tap or key means the player is busy; the request then waits for the next finished figure.
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_review_rest.stop()


## The store's own review prompt, only at a pause over a finished figure (foundry/review_gate.gd).
func _ask_for_review() -> void:
	for sheet in sheet_layer.get_children():
		if sheet.visible:
			return
	if is_done():
		review.maybe_request_review(RELEASE, true)


## A tap turns a loose piece by 45 degrees and selects it.
func tap_piece(i: int) -> void:
	var pieces: Array = entry()["pieces"]
	var st: Dictionary = pieces[i]
	if is_placed(st) or is_done():
		return
	_push_undo()
	st["rot"] = (int(st["rot"]) + 1) % 8
	selected = i
	_clear_hints()
	if coach_step == 1:
		coach_step = 2
	Feedback.play("tap", self)
	persist()
	_refresh()
	if not reduced_motion:
		board.piece_view(i).turn_from(-PI / 4.0)


## Turns the selected loose piece 45 degrees counter-clockwise, the reverse of a tap.
func turn_back_selected() -> void:
	if not _can_turn():
		return
	_push_undo()
	var i := selected
	var st: Dictionary = entry()["pieces"][i]
	st["rot"] = (int(st["rot"]) + 7) % 8
	_clear_hints()
	Feedback.play("tap", self)
	persist()
	_refresh()
	if not reduced_motion:
		board.piece_view(i).turn_from(PI / 4.0)


func _can_turn() -> bool:
	if selected < 0 or selected > 6 or is_done():
		return false
	return not is_placed(entry()["pieces"][selected])


func flip_selected() -> void:
	if not _can_flip():
		return
	_push_undo()
	var st: Dictionary = entry()["pieces"][selected]
	st["flip"] = not bool(st["flip"])
	_clear_hints()
	Feedback.play("tap", self)
	persist()
	_refresh()


func _can_flip() -> bool:
	if selected < 0 or selected > 6 or is_done():
		return false
	return P.TRAY[selected] == "PG" and not is_placed(entry()["pieces"][selected])


func reset_pieces() -> void:
	if _untouched():
		return
	_push_undo()
	progress[str(current_figure()["id"])]["pieces"] = _fresh_pieces()
	selected = -1
	_clear_hints()
	note = ""
	last_seal = 0
	persist()
	_refresh()


func _untouched() -> bool:
	for st in entry()["pieces"]:
		if int(st["rot"]) != 0 or bool(st["flip"]) or is_placed(st) or st["at"] != null:
			return false
	return true


## Outline one empty place of the hidden arrangement. Marks the figure as made with help; never fills it.
## If the player's own arrangement has covered every such place, the pieces placed off the pattern
## go back to the tray first, and the note says so.
## Clears both hint steps and the piece mark note, so no stale mark outlives the outline it pointed at.
func _clear_hints() -> void:
	hint_slot = -1
	hint_piece = -1
	if note == P.NOTE_HINT_PIECE:
		note = ""


## Pressing Hint while an outline shows marks the unplaced tray piece that fits it. Never moves or places a piece.
func show_hint() -> void:
	if is_done():
		return
	if hint_slot >= 0:
		var pieces: Array = entry()["pieces"]
		hint_piece = _tray_index_for(str(current_figure()["pieces"][hint_slot]["type"]), pieces)
		if hint_piece >= 0:
			note = P.NOTE_HINT_PIECE
		Feedback.play("page", self)
		persist()
		_refresh()
		return
	entry()["help"] = true
	hint_piece = -1
	hint_slot = _find_hint()
	if hint_slot < 0:
		if _has_fitted():
			_push_undo()
		var moved := 0
		for st in entry()["pieces"]:
			if st.get("fit") is Array:
				st["fit"] = null
				st["at"] = null
				moved += 1
		hint_slot = _find_hint()
		if moved > 0:
			note = P.NOTE_RETURNED
	Feedback.play("page", self)
	persist()
	_refresh()


func _has_fitted() -> bool:
	for st in entry()["pieces"]:
		if st.get("fit") is Array:
			return true
	return false


func _find_hint() -> int:
	var open_types: Array = []
	var pieces: Array = entry()["pieces"]
	for j in range(7):
		if not is_placed(pieces[j]):
			open_types.append(P.TRAY[j])
	return R.hint_slot(current_figure(), _placed_polys(-1), _filled_except(-1), open_types)


func goto_figure(i: int) -> void:
	index = clampi(i, 0, figures.size() - 1)
	selected = -1
	_clear_hints()
	note = ""
	undo_stack.clear()
	last_seal = 0
	board.load_figure(current_figure())
	board.reduced = reduced_motion
	persist()
	_refresh()
	sheets.close()


## Records the current figure's pieces before a change, so Undo can put them back.
func _push_undo() -> void:
	undo_stack.append(entry()["pieces"].duplicate(true))
	while undo_stack.size() > UNDO_CAP:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and not is_done()


## Puts back the pieces from before the last change to this figure. Hints and the help flag are not undone.
func undo() -> void:
	if not can_undo():
		return
	var snap: Array = undo_stack.pop_back()
	entry()["pieces"] = snap
	selected = -1
	_clear_hints()
	note = ""
	last_seal = 0
	Feedback.play("tap", self)
	persist()
	_refresh()


func next_figure() -> void:
	goto_figure(index + 1)


## First figure after `from`, wrapping to the start, that is not made yet.
## When every other figure is made, the next figure in order (clamped to the last).
func next_unmade(from: int) -> int:
	var n := figures.size()
	for k in range(1, n):
		var j := (from + k) % n
		if not figure_done(j):
			return j
	return mini(from + 1, n - 1)


func next_unmade_figure() -> void:
	goto_figure(next_unmade(index))


func prev_figure() -> void:
	goto_figure(index - 1)


## Gives the board the height left once everything else on the play screen has its room, so the
## header, card, tray, status card and every key row fit on one screen without scrolling (App Review,
## guideline 4: controls cut off on a small window). Room is kept for the coach card and the Turn
## back/Flip row, so the card does not jump when they appear; a finished figure's empty tray makes
## room for the win card.
func _fit_board() -> void:
	if board == null or page == null or not is_instance_valid(scroll):
		return
	var visible_h := scroll.size.y - 10.0 - 16.0
	if visible_h <= 0.0:
		return
	var sep := float(page.get_theme_constant("separation"))
	var others := 0.0
	var rows := 1  # the board itself
	for c in page.get_children():
		var ctl := c as Control
		if ctl == null or ctl == board or ctl == coach_card or ctl == win_card or ctl == piece_row:
			continue
		if not ctl.visible:
			continue
		others += ctl.get_combined_minimum_size().y
		rows += 1
	others += coach_card.get_combined_minimum_size().y  # the win card takes the emptied tray's place
	others += maxf(piece_row.get_combined_minimum_size().y, undo_btn.get_combined_minimum_size().y)
	rows += 2
	board.set_height_budget(visible_h - others - sep * float(rows - 1))


func _refresh(fade: bool = false) -> void:
	var fig := current_figure()
	var e := entry()
	var done := is_done()
	board.refresh(e["pieces"], selected, hint_slot, done, fade, guides_shown(), hint_piece)
	name_label.text = fig_name(fig)
	var chapter := I18n.t(str(fig["chapter"]))
	var today: bool = fig["chapter"] == STUDIES and index == todays_study()
	caption_label.text = I18n.t("%s · %d of %d · Today's study" if today else "%s · %d of %d") % [chapter, index + 1, figures.size()]
	var coach_text := ""
	if note != "":
		coach_text = note
	elif coach_step < COACH_DONE:
		coach_text = P.COACH[mini(coach_step, P.COACH.size() - 1)]
	elif not classic_seen and not guides_shown():
		coach_text = P.NOTE_CLASSIC
	coach_card.visible = coach_text != "" and not done
	coach_label.text = I18n.t(coach_text)
	win_card.visible = done
	win_title.text = _finished_line(fig)
	win_sub.text = _finished_detail(fig, bool(e["help"]))
	turn_back_btn.visible = _can_turn()
	flip_btn.visible = _can_flip()
	piece_row.visible = turn_back_btn.visible or flip_btn.visible
	hint_btn.disabled = done
	undo_btn.disabled = not can_undo()
	reset_btn.disabled = _untouched()
	prev_btn.disabled = index == 0
	next_btn.disabled = index == figures.size() - 1
	win_next_btn.disabled = next_unmade(index) == index
	_fit_board.call_deferred()


func _finished_line(fig: Dictionary) -> String:
	if fig["chapter"] == STUDIES:
		return I18n.t("%s is finished.") % fig_name(fig)
	return I18n.t("The %s is finished.") % I18n.in_sentence(fig_name(fig))


func _finished_detail(fig: Dictionary, help: bool) -> String:
	var lines: Array = [I18n.t("Made with help.") if help else I18n.t("Made without help.")]
	var ch := _chapter_counts(str(fig["chapter"]))
	var chapter := I18n.t(str(fig["chapter"]))
	if ch.x == ch.y:
		lines.append(I18n.t("Every figure in %s is made.") % chapter)
	else:
		lines.append(I18n.t("%s: %d of %d made.") % [chapter, ch.x, ch.y])
	if last_seal > 0:
		lines.append(I18n.t("Seal earned: %s.") % I18n.t(M.NAMES[last_seal]))
	return "\n".join(lines)


func _open_menu() -> void:
	sheets.open_menu()


func _open_chapters() -> void:
	sheets.open_chapters()


# ── QA hooks (used by tests and tools/qa_shot.gd) ───────────────────────────
func qa_reset(_seed_value: int) -> void:
	progress = {}
	index = 0
	undo_stack.clear()
	last_seal = 0
	coach_step = 0
	selected = -1
	_clear_hints()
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


## A mode may end in "@<locale>" (for example "mid@de") to capture or test in that language.
func qa_mode(mode: String) -> void:
	var parts := mode.split("@")
	if parts.size() > 1:
		set_language(parts[1])
		relocalize()
	reduced_motion = true
	motion.reduced_motion = true
	board.reduced = true
	match parts[0]:
		"mid":
			qa_reset(0)
			goto_figure(QA_MID_INDEX)
			qa_play_moves(4)
		"win":
			qa_reset(0)
			goto_figure(0)
			qa_play_moves(7)
		"study":
			qa_reset(0)
			coach_step = COACH_DONE
			classic_seen = true
			goto_figure(_index_of("studies-07"))
			qa_play_moves(3)
		"swan":
			qa_reset(0)
			coach_step = COACH_DONE
			goto_figure(_index_of("creatures-02"))
			qa_play_moves(7)
		"hint":
			qa_reset(0)
			coach_step = COACH_DONE
			classic_seen = true
			goto_figure(QA_MID_INDEX)
			qa_play_moves(3)
			show_hint()
			show_hint()
		"turn":
			qa_reset(0)
			coach_step = COACH_DONE
			classic_seen = true
			goto_figure(QA_MID_INDEX)
			tap_piece(6)
		"gallery_creatures":
			sheets.open_gallery()
			get_tree().create_timer(0.2).timeout.connect(sheets.scroll_gallery_to.bind(_index_of("creatures-01")))
		"menu":
			sheets.open_menu()
		"help":
			sheets.open_help()
		"chapter":
			sheets.open_chapters()
		"gallery":
			sheets.open_gallery()
		"language":
			sheets.open_language()
		_:
			pass
