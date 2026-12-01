extends RefCounted
## Table layout for Cribbage Table: positions every card for the current phase
## and for the counting show, and sizes the count disc and its tags. Visual only.
## Reads state from the host (main.gd) and never changes it. Cards glide between
## spots unless a snap is requested (table resize) or Reduce motion is on.

const R = preload("res://scripts/rules.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")

# Table geometry (table-local pixels; the table is full page width).
const TABLE_H := 336.0
const OPP_Y := 0.0
const PILE_Y := 52.0
const PLAY_Y := 156.0
const HAND_Y := 240.0
const HAND_W := 68.0
const HAND_H := 96.0
const OPP_W := 30.0
const OPP_H := 44.0
const PLAY_W := 52.0
const PLAY_H := 76.0
const COUNT_W := 60.0
const COUNT_H := 84.0
const PILE_W := 56.0
const PILE_H := 80.0
const DISC_SIZE := Vector2(176, 96)
const DISC_SIZE_SMALL := Vector2(132, 60)

var host = null
var snap := false


func _init(h) -> void:
	host = h


## Re-lays the table after a size change without gliding cards across the old layout.
func snap_place() -> void:
	snap = true
	place_all()
	snap = false


func table_w() -> float:
	var table: Control = host.table
	return table.size.x if table != null and table.size.x > 1.0 else 360.0


## Positions every card for the current phase.
func place_all() -> void:
	var table: Control = host.table
	if table == null or not host.is_inside_tree():
		return
	var tw := table_w()
	var place: Dictionary = {}
	var hands: Array = host.hands
	var phase: String = host.phase
	var starter: int = host.starter
	var showing_count: bool = host.show_count and not host.count_steps.is_empty()
	# Computer's hand, face down, fanned at the top.
	var n_opp: int = hands[1].size()
	for i in n_opp:
		var step := minf(14.0, (tw - OPP_W) / maxf(1.0, n_opp - 1.0))
		var x0: float = (tw - (OPP_W + step * (n_opp - 1))) * 0.5
		place[hands[1][i]] = {"pos": Vector2(x0 + i * step, OPP_Y), "size": Vector2(OPP_W, OPP_H),
			"rot": deg_to_rad((i - (n_opp - 1) * 0.5) * 2.0), "back": true}
	# Starter, cut face up at the left of the centre.
	if starter >= 0 and phase != "discard":
		place[starter] = {"pos": Vector2(0, PILE_Y), "size": Vector2(PILE_W, PILE_H), "rot": 0.0}
	if showing_count:
		_place_count(place, tw)
	else:
		_place_play(place, tw, phase)
	for c in place:
		_apply_card(c, place[c])
	for c in host.faces:
		if not place.has(c):
			var hidden: CardFace = host.faces[c]
			hidden.visible = false
			hidden.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_disc(tw)


## Your hand along the bottom, cards played to the count, and the crib pile.
func _place_play(place: Dictionary, tw: float, phase: String) -> void:
	var hand: Array = host.hands[0]
	var selected: Array = host.selected
	var n: int = hand.size()
	var legal: Array = R.legal(hand, host.total) if phase == "peg" else []
	var live_hand: bool = phase == "discard" or (phase == "peg" and host.turn == 0)
	for i in n:
		var c: int = hand[i]
		var step := minf(64.0, (tw - HAND_W) / maxf(1.0, n - 1.0))
		var x0: float = (tw - (HAND_W + step * (n - 1))) * 0.5
		var lifted: bool = c in selected
		place[c] = {"pos": Vector2(x0 + i * step, HAND_Y - (12.0 if lifted else 0.0)),
			"size": Vector2(HAND_W, HAND_H), "rot": deg_to_rad((i - (n - 1) * 0.5) * 2.4),
			"lifted": lifted, "live": live_hand,
			"dimmed": phase == "peg" and not c in legal, "z": 1 if lifted else 0}
	# Cards played to the count, overlapping left to right. A computer card
	# stays face down until its reveal delay ends (host.held).
	var seq: Array = host.seq
	var held: Array = host.held
	var m: int = seq.size()
	var pstep := minf(26.0, (tw - PLAY_W) / maxf(1.0, m - 1.0))
	var px0: float = (tw - (PLAY_W + pstep * (m - 1))) * 0.5
	for i in m:
		place[seq[i]] = {"pos": Vector2(px0 + i * pstep, PLAY_Y), "size": Vector2(PLAY_W, PLAY_H),
			"rot": deg_to_rad((i % 3 - 1) * 2.0), "back": held.has(seq[i])}
	# Crib pile, face down until the show.
	if phase == "discard" or phase == "peg":
		var crib: Array = host.crib
		for i in crib.size():
			place[crib[i]] = {"pos": Vector2(tw - PILE_W - i * 1.5, PILE_Y - i * 1.5), "size": Vector2(PILE_W, PILE_H),
				"rot": 0.0, "back": true, "badge": "Crib" if i == crib.size() - 1 else ""}


func stage_cards(stage: int) -> Array:
	if stage == 0:
		return host.kept[1 - host.count_dealer]
	if stage == 1:
		return host.kept[host.count_dealer]
	return host.crib


func _place_count(place: Dictionary, tw: float) -> void:
	var steps: Array = host.count_steps
	var index: int = host.count_index
	var stage := 0 if index == 0 else int(steps[index - 1]["stage"])
	var highlight: Array = [] if index == 0 else steps[index - 1]["cards"]
	var cards := stage_cards(stage)
	var n: int = cards.size()
	var step := minf(68.0, (tw - COUNT_W) / maxf(1.0, n - 1.0))
	var x0: float = (tw - (COUNT_W + step * (n - 1))) * 0.5
	for i in n:
		var c: int = cards[i]
		var lifted := c in highlight
		place[c] = {"pos": Vector2(x0 + i * step, PLAY_Y - (4.0 if lifted else 0.0)), "size": Vector2(COUNT_W, COUNT_H),
			"rot": deg_to_rad((i - (n - 1) * 0.5) * 1.5), "lifted": lifted,
			"dimmed": not highlight.is_empty() and not lifted, "z": 1 if lifted else 0}


## The count disc is smaller during discard, where it only shows "Crib 0 of 2".
func _place_disc(tw: float) -> void:
	var disc: Panel = host.disc
	var phase: String = host.phase
	var small := phase == "discard"
	disc.size = DISC_SIZE_SMALL if small else DISC_SIZE
	disc.position = Vector2((tw - disc.size.x) * 0.5, PILE_Y)
	var top: Label = host.disc_top
	var num: Label = host.disc_num
	top.position = Vector2(0, 6.0 if small else 12.0)
	top.size = Vector2(disc.size.x, 20.0 if small else 22.0)
	num.position = Vector2(0, 24.0 if small else 30.0)
	num.size = Vector2(disc.size.x, 32.0 if small else 58.0)
	num.add_theme_font_size_override("font_size", 26 if small else 42)
	var crib_tag: Label = host.crib_tag
	var starter_tag: Label = host.starter_tag
	crib_tag.position = Vector2(tw - 120, PILE_Y - 24)
	starter_tag.visible = host.starter >= 0 and phase != "discard"
	crib_tag.visible = (phase == "discard" or phase == "peg") and not host.crib.is_empty()


func _apply_card(c: int, pl: Dictionary) -> void:
	var f: CardFace = host._face(c)
	var sz: Vector2 = pl["size"]
	f.custom_minimum_size = sz
	f.size = sz
	f.pivot_offset = sz * 0.5
	f.visible = true
	f.face_down = pl.get("back", false)
	f.lifted = pl.get("lifted", false)
	f.dimmed = pl.get("dimmed", false)
	f.badge = pl.get("badge", "")
	f.z_index = int(pl.get("z", 0))
	f.rotation = float(pl.get("rot", 0.0))
	var live: bool = pl.get("live", false)
	f.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	f.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
	_move(f, pl["pos"])


func _move(f: CardFace, to: Vector2) -> void:
	if snap or not f.has_meta("placed") or host.reduced_motion or not host.is_inside_tree() or f.position.is_equal_approx(to):
		f.set_meta("placed", true)
		f.position = to
		return
	var old: Variant = f.get_meta("mv") if f.has_meta("mv") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw: Tween = host.create_tween()
	f.set_meta("mv", tw)
	tw.tween_property(f, "position", to, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
