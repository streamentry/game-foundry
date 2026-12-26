extends RefCounted
## The walk row that replaces Undo, Hint and Lanes once a game is over: one hedge back, one
## hedge on, and Play again or Play from here. Looking back moves through a finished game
## without changing it; main.gd keeps the state (walk, walk_at) and the saved game.

const R = preload("res://scripts/rules.gd")
const Arrow = preload("res://scripts/arrow.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")

var host = null
var back: Button
var on: Button
var play: Button


func _init(h) -> void:
	host = h


## Adds the three controls to the action row. They are rebuilt with the screen.
func build(row: Container) -> void:
	var rtl: bool = host.is_layout_rtl()
	back = host.ghost("", I18n.t("One hedge back"), 60)
	back.name = "WalkBack"
	back.icon = Arrow.texture(host.pal["ink"], Arrow.points_left(true, rtl))
	on = host.ghost("", I18n.t("One hedge on"), 60)
	on.name = "WalkOn"
	on.icon = Arrow.texture(host.pal["ink"], Arrow.points_left(false, rtl))
	play = host.ghost(I18n.t("Play from here"), I18n.t("Play from here"), 200)
	play.name = "WalkPlay"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in [back, on]:
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_color_override("icon_disabled_color", Color(host.pal["soft"], 0.75))
		b.add_theme_color_override("icon_pressed_color", host.pal["on_hedge"])
		b.add_theme_color_override("icon_hover_pressed_color", host.pal["on_hedge"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._on(back, func() -> void: go_to(host.position() - 1))
	host._on(on, func() -> void: go_to(host.position() + 1))
	host._on(play, func() -> void: _play_or_again())
	for b in [back, on, play]:
		b.visible = false
		row.add_child(b)


## Shows the walk row when the game is over and the game row otherwise. A focused button that
## goes away while a keyboard is used hands focus to Play.
func refresh() -> void:
	var was: Control = host.get_viewport().gui_get_focus_owner()
	var done: bool = host.is_done() and not host.result_pending
	var at: int = host.position()
	var total: int = host.full_log().size()
	for b in [host.undo_btn, host.hint_btn, host.lanes_btn]:
		b.visible = not done
	for b in [back, on, play]:
		b.visible = done
	back.disabled = at <= 0
	on.disabled = at >= total
	play.text = I18n.t("Play again") if at >= total else I18n.t("Play from here")
	play.accessibility_name = play.text
	if host.using_keys and done and was != null and was in [host.undo_btn, host.hint_btn, host.lanes_btn, back, on]:
		if not was.is_visible_in_tree() or (was as BaseButton).disabled:
			play.grab_focus(not host.using_keys)


## The status line while looking back: the result at the end, the costly hedge when it is the
## one just planted, otherwise the position.
func status() -> String:
	var total: int = host.full_log().size()
	var at: int = host.walk_at
	if at >= total:
		return host.result_text()
	var c: Dictionary = host.costly_hedge()
	if not c.is_empty() and at == int(c["at"]) + 1:
		return I18n.t("Hedge %d gave away %d. A safe hedge was open.") % [at, c["gave"]]
	return I18n.t("Hedge %d of %d") % [at, total]


## From the result sheet: opens the costly hedge, or the last step when no hedge qualifies.
func look_back() -> void:
	var c: Dictionary = host.costly_hedge()
	go_to(int(c["at"]) + 1 if not c.is_empty() else host.full_log().size() - 1)


## Android's Back while looking back. False when the end is already shown.
func back_to_end() -> bool:
	if host.walk_at < 0 or host.walk_at >= host.walk.size():
		return false
	go_to(host.walk.size())
	return true


## Shows the board after the first k hedges of the finished game. Saved data is not touched.
func go_to(k: int) -> void:
	var full: Array = host.full_log().duplicate()
	host.walk = full
	host.walk_at = clampi(k, 0, full.size())
	host.epoch += 1  # a result sheet still waiting for its delay is dropped
	host.result_pending = false
	host.busy = false
	host.st = R.replay(host.st["n"], host.st["first"], full.slice(0, host.walk_at))
	host._clear_marks()
	host.render()


func _play_or_again() -> void:
	if host.position() >= host.full_log().size():
		host.new_game()
	else:
		play_from()


## A practice game from the position being looked at. It is not counted and changes no record.
func play_from() -> void:
	if host.walk_at < 0 or host.walk_at >= host.walk.size():
		return
	host.epoch += 1
	host.data["practice"] = true
	host.data["counted"] = false
	host.data["game_no"] = int(host.data["game_no"]) + 1
	host.st = R.replay(host.st["n"], host.st["first"], host.walk.slice(0, host.walk_at))
	host._forget_walk()
	host._clear_marks()
	Feedback.play("page", host)
	host.persist()
	host.render()
	if host._computers_turn():
		host._start_computer()
