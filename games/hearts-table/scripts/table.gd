extends RefCounted
## Hearts Table layout: your hand in two rows under the table, the four trick
## spots around the centre, seat chips, the hearts badge and the pass arrow. Visual
## only: reads the host's state and never changes it. Cards glide between spots
## unless a snap is asked for (resize) or Reduce motion is on.

const R = preload("res://scripts/rules.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")

## The table takes whatever height is left on the page; these are its floors.
const TABLE_MIN := 300.0
const TABLE_MIN_COMPACT := 214.0
const CHIP_W := 88.0
const CHIP_MAX_W := 128.0  # long seat names in some languages (Zulu "Ntshonalanga") fit on one line


## A seat chip is wide enough for its name on one line, between CHIP_W and CHIP_MAX_W.
static func chip_width(name_l: Label) -> float:
	var f := name_l.get_theme_font("font")
	var size := name_l.get_theme_font_size("font_size")
	var text_w: float = f.get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if f != null else 0.0
	return clampf(ceilf(text_w) + 20.0, CHIP_W, CHIP_MAX_W)
const CHIP_TOP_H := 44.0
## Short screens (an iPhone SE is 667 pt tall) get smaller cards so the hand
## and the action row stay on screen without scrolling.
const COMPACT_BELOW_H := 760.0
const FULL := {"hand": Vector2(68, 96), "gap": 62.0, "area": 186.0, "trick": Vector2(60, 84)}
const SMALL := {"hand": Vector2(58, 82), "gap": 50.0, "area": 154.0, "trick": Vector2(48, 66)}
const GLIDE_S := 0.22
const COLLECT_S := 0.35

var host = null
var hand_area: Control
var compact := false
var snap := false
var flying: Dictionary = {}


func _init(h) -> void:
	host = h


func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func _tw() -> float:
	var t: Control = host.table
	return t.size.x if t != null and t.size.x > 1.0 else 386.0


func _th() -> float:
	var t: Control = host.table
	return t.size.y if t != null and t.size.y > 1.0 else table_min()


func dims() -> Dictionary:
	return SMALL if compact else FULL


func table_min() -> float:
	return TABLE_MIN_COMPACT if compact else TABLE_MIN


func hand_area_h() -> float:
	return dims()["area"]


## Side chips sit in the top corners when the table is narrow or short, so
## they never sit under a played card.
func side_chips_up() -> bool:
	return compact or _tw() < 370.0


func center() -> Vector2:
	var th := _th()
	var tsz: Vector2 = dims()["trick"]
	# Partner's card must clear Partner's chip at the top of the table.
	var y := maxf(th * 0.5 + 2.0, CHIP_TOP_H + 6.0 + tsz.y + 6.0)
	return Vector2(_tw() * 0.5, y)


## Where a seat's played card sits, and where its cards come from.
func trick_spot(seat: int) -> Vector2:
	var c := center()
	var t: Vector2 = dims()["trick"]
	var side := t.x + 8.0
	match seat:
		0:
			return c + Vector2(-t.x * 0.5, 6)
		1:
			return c + Vector2(-t.x * 0.5 - side, -t.y * 0.5)
		2:
			return c + Vector2(-t.x * 0.5, -t.y - 6)
		_:
			return c + Vector2(-t.x * 0.5 + side, -t.y * 0.5)


func seat_origin(seat: int) -> Vector2:
	var tw := _tw()
	var t: Vector2 = dims()["trick"]
	var side_y: float = 4.0 if side_chips_up() else center().y - t.y * 0.5
	match seat:
		0:
			return Vector2(tw * 0.5 - t.x * 0.5, _th() + 20)
		1:
			return Vector2(6, side_y)
		2:
			return Vector2(tw * 0.5 - t.x * 0.5, 0)
		_:
			return Vector2(tw - t.x - 6, side_y)


func _hand_offset() -> Vector2:
	if hand_area == null:
		return Vector2(0, _th() + 46)
	return hand_area.position - (host.table as Control).position


func place_all() -> void:
	var table: Control = host.table
	if table == null or not host.is_inside_tree():
		return
	var place: Dictionary = {}
	_place_hand(place)
	_place_trick(place)
	for c in place:
		_apply(c, place[c])
	for c in host.faces:
		if not place.has(c) and not flying.has(c):
			var f: CardFace = host.faces[c]
			f.visible = false
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f.focus_mode = Control.FOCUS_NONE
	_place_fixtures()


func _place_hand(place: Dictionary) -> void:
	var hand: Array = host.hands[0]
	var n := hand.size()
	if n == 0:
		return
	var aw := _tw()
	var hsz: Vector2 = dims()["hand"]
	var row_gap: float = dims()["gap"]
	var top_n := (n + 1) / 2
	var passing: bool = host.phase == "pass"
	var live: bool = passing or (host.phase == "play" and host.turn == 0)
	var legal: Array = hand if passing else (R.legal(hand, host.trick, host.broken, host.first_trick()) if live else [])
	var off := _hand_offset()
	for i in n:
		var c: int = hand[i]
		var row := 0 if i < top_n else 1
		var cols := top_n if row == 0 else n - top_n
		var k := i if row == 0 else i - top_n
		var step := minf(hsz.x - 10.0, (aw - hsz.x) / maxf(1.0, cols - 1.0))
		var x0 := (aw - (hsz.x + step * (cols - 1))) * 0.5
		var y := off.y + 10.0 + row * row_gap
		var dim: bool = live and not c in legal
		if dim:
			y += 8.0
		var lifted: bool = c == host.selected or c in host.pass_pick
		place[c] = {"pos": Vector2(x0 + k * step, y), "size": hsz, "lifted": lifted,
			"dimmed": dim, "live": live, "z": 2 + row, "rot": deg_to_rad((k - (cols - 1) * 0.5) * 1.2)}


func _place_trick(place: Dictionary) -> void:
	var trick: Array = host.trick
	var wi := R.winning_index(trick)
	for i in trick.size():
		var seat := R.seat_of(host.leader, i)
		place[trick[i]] = {"pos": trick_spot(seat), "size": dims()["trick"], "from": seat_origin(seat),
			"lifted": i == wi and trick.size() > 1, "z": 1 + i, "rot": deg_to_rad([-3.0, 2.0, -1.5, 3.0][seat])}


func _place_fixtures() -> void:
	var tw := _tw()
	var c := center()
	var hud = host.hud
	var up := side_chips_up()
	for s in [1, 2, 3]:
		var box: Control = hud.chips[s]["box"]
		# Only North's chip grows for a long name: side chips would slide under the cards
		# West and East play, and in the compact top row three chips share the width.
		var w := chip_width(hud.chips[s]["name"]) if s == 2 else CHIP_W
		if up:
			w = minf(w, (tw - 24.0) / 3.0)
		box.size = Vector2(w, box.get_combined_minimum_size().y)
		var side_y: float = 4.0 if up else c.y - box.size.y * 0.5
		match s:
			1:
				box.position = Vector2(6, side_y)
			2:
				box.position = Vector2((tw - w) * 0.5, 4)
			3:
				box.position = Vector2(tw - w - 6, side_y)
	var badge: Control = hud.heart_badge
	badge.size = Vector2(36, 36)
	badge.position = Vector2(12, _th() - 48)
	var arrow: Control = hud.pass_arrow
	var a := clampf(_th() - CHIP_TOP_H - 24.0, 80.0, 140.0)
	arrow.size = Vector2(a, a)
	arrow.position = Vector2((tw - a) * 0.5, CHIP_TOP_H + maxf(4.0, (_th() - CHIP_TOP_H - a) * 0.5))


func _apply(c: int, pl: Dictionary) -> void:
	var f: CardFace = host.face(c)
	var sz: Vector2 = pl["size"]
	f.custom_minimum_size = sz
	f.size = sz
	f.pivot_offset = sz * 0.5
	var was_hidden := not f.visible
	f.visible = true
	f.modulate.a = 1.0
	f.scale = Vector2.ONE
	f.face_down = false
	f.lifted = pl.get("lifted", false)
	f.dimmed = pl.get("dimmed", false)
	f.z_index = int(pl.get("z", 0))
	f.rotation = float(pl.get("rot", 0.0))
	var live: bool = pl.get("live", false)
	f.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	f.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
	if was_hidden and pl.has("from") and not host.reduced_motion:
		f.position = pl["from"]
		f.set_meta("placed", true)
	_move(f, pl["pos"])


func _move(f: CardFace, to: Vector2) -> void:
	var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if snap or not f.has_meta("placed") or host.reduced_motion or host.instant or not host.is_inside_tree() or f.position.is_equal_approx(to):
		f.set_meta("placed", true)
		f.position = to
		return
	var tw: Tween = host.create_tween()
	f.set_meta("mv", tw)
	tw.tween_property(f, "position", to, GLIDE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Slides a finished trick toward its winner and fades it out.
func collect(cards: Array, winner: int) -> void:
	if host.reduced_motion or host.instant or not host.is_inside_tree():
		return
	var to := seat_origin(winner)
	for c in cards:
		var f: CardFace = host.face(c)
		flying[c] = true
		var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		var tw: Tween = host.create_tween().set_parallel(true)
		f.set_meta("mv", tw)
		tw.tween_property(f, "position", to, COLLECT_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(f, "scale", Vector2(0.6, 0.6), COLLECT_S)
		tw.tween_property(f, "modulate:a", 0.0, COLLECT_S)
		tw.chain().tween_callback(func() -> void:
			flying.erase(c)
			if not c in host.trick and not c in host.hands[0]:
				f.visible = false
				f.modulate.a = 1.0
				f.scale = Vector2.ONE)
