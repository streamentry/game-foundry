extends RefCounted
## Euchre Table layout: your hand in one row under the table, the four trick
## spots around the centre, the turned card, seat chips, the trump badge and the calling row. Visual
## only: reads the host's state and never changes it. Cards glide between spots
## unless a snap is asked for (resize) or Reduce motion is on.

const R = preload("res://scripts/rules.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")

## The table takes whatever height is left on the page; these are its floors.
const TABLE_MIN := 300.0
const TABLE_MIN_COMPACT := 214.0
const CHIP_W := 88.0
const CHIP_TOP_H := 62.0
## Short screens (an iPhone SE is 667 pt tall) get smaller cards so the hand
## and the action row stay on screen without scrolling.
const COMPACT_BELOW_H := 760.0
const FULL := {"hand": Vector2(74, 104), "gap": 0.0, "area": 138.0, "trick": Vector2(60, 84)}
const SMALL := {"hand": Vector2(64, 90), "gap": 0.0, "area": 118.0, "trick": Vector2(48, 66)}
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


## Side chips sit in the top corners when the table is narrow or short, or
## while the bid pad is up, so they never sit under a played card.
func side_chips_up() -> bool:
	return compact or _tw() < 370.0 or (host.hud != null and host.hud.call_row != null and host.hud.call_row.visible)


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
	_place_up(place)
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
	var live: bool = (host.phase == "play" or host.phase == "discard") and host.turn == 0
	var legal: Array = R.legal(hand, host.trick, host.trump) if host.phase == "play" and live else hand.duplicate()
	var off := _hand_offset()
	var step := minf(hsz.x - 8.0, (aw - hsz.x) / maxf(1.0, n - 1.0))
	var x0 := (aw - (hsz.x + step * (n - 1))) * 0.5
	for i in n:
		var c: int = hand[i]
		var y := off.y + 22.0
		var dim: bool = live and not c in legal
		if dim:
			y += 8.0
		var lifted: bool = c == host.selected
		place[c] = {"pos": Vector2(x0 + i * step, y), "size": hsz, "lifted": lifted,
			"dimmed": dim, "live": live, "z": 2 + i, "rot": deg_to_rad((i - (n - 1) * 0.5) * 1.4)}


func _place_trick(place: Dictionary) -> void:
	var trick: Array = host.trick
	var wi := R.winning_index(trick, host.trump)
	for i in trick.size():
		var seat: int = host.trick_seats[i]
		place[trick[i]] = {"pos": trick_spot(seat), "size": dims()["trick"], "from": seat_origin(seat),
			"lifted": i == wi and trick.size() > 1, "z": 1 + i, "rot": deg_to_rad([-3.0, 2.0, -1.5, 3.0][seat])}


## The turned card sits face up in the middle while trump is being called.
func _place_up(place: Dictionary) -> void:
	if not host.calling() or host.up < 0:
		return
	var t: Vector2 = dims()["trick"]
	var c := center()
	place[host.up] = {"pos": Vector2(c.x - t.x * 0.5, c.y - t.y - 8.0), "size": t, "from": seat_origin(host.dealer),
		"lifted": false, "z": 1, "rot": 0.0, "dimmed": host.phase == "call2"}


func _place_fixtures() -> void:
	var tw := _tw()
	var c := center()
	var hud = host.hud
	var up := side_chips_up()
	for s in [1, 2, 3]:
		var box: Control = hud.chips[s]["box"]
		box.size = Vector2(CHIP_W, box.get_combined_minimum_size().y)
		var side_y: float = 4.0 if up else c.y - box.size.y * 0.5
		match s:
			1:
				box.position = Vector2(6, side_y)
			2:
				box.position = Vector2((tw - CHIP_W) * 0.5, 4)
			3:
				box.position = Vector2(tw - CHIP_W - 6, side_y)
	var badge: Control = hud.trump_badge
	badge.size = Vector2(44, 44)
	badge.position = Vector2(10, _th() - 54)
	var row: Control = hud.call_row
	var rs := row.get_combined_minimum_size()
	row.size = rs
	var tsz: Vector2 = dims()["trick"]
	row.position = Vector2((tw - rs.x) * 0.5, minf(_th() - rs.y - 6.0, c.y + 8.0))
	row.z_index = 10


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
