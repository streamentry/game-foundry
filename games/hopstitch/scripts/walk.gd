extends RefCounted
## The walk row that replaces Undo, Hint and Move once a game is over: one turn back, one
## turn on, and Play again or Play from here. Looking back moves through a finished game
## without changing it; main.gd keeps the saved game and the host's state.

const R = preload("res://scripts/rules.gd")
const Arrow = preload("res://scripts/arrow.gd")
const LookBack = preload("res://scripts/look_back.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")

var host = null
var back: Button
var on: Button
var play: Button
var list: Array = []  # the turns, from LookBack.turns
var full: Dictionary = {}  # the finished game being looked at
var at := -1  # -1: not looking back; 0..list.size()-1: that turn; list.size(): the end


func _init(h) -> void:
	host = h


## Adds the three controls to the action row. They are rebuilt with the screen.
func build(row: Container) -> void:
	var rtl: bool = host.is_layout_rtl()
	back = host.pill("", I18n.t("One turn back"), 60)
	back.name = "WalkBack"
	back.icon = Arrow.texture(Color.WHITE, Arrow.points_left(true, rtl))
	on = host.pill("", I18n.t("One turn on"), 60)
	on.name = "WalkOn"
	on.icon = Arrow.texture(Color.WHITE, Arrow.points_left(false, rtl))
	play = host.pill(I18n.t("Play from here"), I18n.t("Play from here"), 200, true)
	play.name = "WalkPlay"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in [back, on]:
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_color_override("icon_disabled_color", Color(host.pal["soft"], 0.75))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._on(back, _back)
	host._on(on, func() -> void: go_to(at + 1))
	host._on(play, _play_or_again)
	for b in [back, on, play]:
		b.visible = false
		row.add_child(b)


func active() -> bool:
	return at >= 0


## Starts looking back: opens on the turn with the widest gap, or the end when there are no turns.
func begin() -> void:
	full = host.st.duplicate(true)
	list = LookBack.turns(full, int(host.data["lead"]))
	var w := LookBack.widest(list)
	go_to(list.size() if list.is_empty() else (w if w >= 0 else list.size() - 1))


## Shows the board before turn k, or the finished game at the end. Saved data is not touched.
func go_to(k: int) -> void:
	at = clampi(k, 0, list.size())
	host.epoch += 1  # a result sheet still waiting for its delay is dropped
	host.result_pending = false
	host.busy = false
	if at < list.size():
		host.st = R.replay(full["n"], full["first"], full["log"].slice(0, list[at]["at"]))
	else:
		host.st = full.duplicate(true)
	host._clear_marks()
	host.star.land()
	host.render()


## Ends looking back and drops the finished game it kept.
func forget() -> void:
	list = []
	full = {}
	at = -1


## The paths of your move at this turn, as the star draws them. Empty at the end.
func mine() -> Array:
	if not active() or at >= list.size():
		return []
	return [list[at]["path"]]


## The missed hop at this turn, when there is one. Empty at the end.
func missed() -> Array:
	if not active() or at >= list.size() or list[at]["open"].is_empty():
		return []
	return [list[at]["open"]]


## Shows the walk row when the game is over and the game row otherwise.
func refresh() -> void:
	if back == null:
		return
	var was: Control = host.get_viewport().gui_get_focus_owner()
	var done: bool = host.is_done() and not host.result_pending
	for b in [host.undo_btn, host.hint_btn, host.move_btn]:
		b.visible = not done
	for b in [back, on, play]:
		b.visible = done
	var end := not active() or at >= list.size()
	back.disabled = active() and at <= 0
	on.disabled = end
	play.text = I18n.t("Play again") if end else I18n.t("Play from here")
	play.accessibility_name = play.text
	_pass_focus(was, done)


## A focused button that goes away while a keyboard is used hands focus on. Never to Play when
## there is another way: pressing Enter once too often must not replace the finished game.
func _pass_focus(was: Control, done: bool) -> void:
	if not host.using_keys or was == null or not was in [host.undo_btn, host.hint_btn, host.move_btn, back, on, play]:
		return
	if was.is_visible_in_tree() and not (was as BaseButton).disabled:
		return
	var order: Array = [on, back, play] if done and was == back else ([back, on, play] if done else [host.hint_btn, host.menu_btn])
	for b in order:
		if not b.disabled:
			b.grab_focus(not host.using_keys)
			return


## The status line while looking back: the result at the end, a missed hop's counts, or the turn.
func status() -> String:
	if not active() or at >= list.size():
		return host.result_text()
	var t: Dictionary = list[at]
	if not t["open"].is_empty():
		return I18n.t("Turn %d. Rows closer: your move %d, this hop %d.") % [at + 1, t["rows"], t["open_rows"]]
	return I18n.t("Turn %d of %d") % [at + 1, list.size()]


## Android's Back while looking back. False when the end is already shown or nothing is open.
func back_to_end() -> bool:
	if not active() or at >= list.size():
		return false
	go_to(list.size())
	return true


## Back from the result: starts looking back, or steps one turn back while looking.
func _back() -> void:
	if active():
		go_to(at - 1)
	else:
		begin()


func _play_or_again() -> void:
	if not active() or at >= list.size():
		host.new_game()
	else:
		play_from()


## A practice game from the position being looked at. It is not counted and changes no record.
func play_from() -> void:
	if not active() or at >= list.size():
		return
	host.epoch += 1
	host.data["practice"] = true
	host.data["lead"] = host.st["log"].size()  # Undo stops here; the moves before are the other game's
	host.data["counted"] = false
	host.data["game_no"] = int(host.data["game_no"]) + 1
	forget()
	host._clear_marks()
	Feedback.play("page", host)
	host.persist()
	host.render()
