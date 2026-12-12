# Every tap answers (QA checklist F1). Loads the real main scene in the real window at the
# phone canvas (run with --resolution 414x896) and taps every visible tappable control (buttons
# and board cells that take input) through Input, the way a touch arrives on a device:
# scroll it into view, wait for the screen to settle, film 100 ms with no input (so an idle
# animation is not mistaken for an answer), then tap (down, up 50 ms later) and check every
# frame drawn in the 100 ms after the finger went down. A control answers when pixels inside it
# (plus an 8 px margin) changed in one of those frames and did not change without a tap.
# Run from the game directory:
#   Godot --path games/<slug> --windowed --resolution 414x896 --script <abs>/tap_response.gd -- <limit>
# Prints "TAP <slug> controls=N answered=A silent=S busy=B" and one line per silent or busy control.
extends SceneTree

const MIN_CHANGED := 12
var app: Node


func _initialize() -> void:
	call_deferred("_run")


func _wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)


func _takes_input(c: Control) -> bool:
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is Label or c is RichTextLabel or c.mouse_filter != Control.MOUSE_FILTER_STOP or c == app:
		return false
	var scr: Script = c.get_script()
	if scr:
		for m in scr.get_script_method_list():
			if m["name"] == "_gui_input":
				return true
	return not c.get_signal_connection_list("gui_input").is_empty()


func _tappable(node: Node, acc: Array) -> void:
	if node is Control and node.is_visible_in_tree() and _takes_input(node):
		var r: Rect2 = (node as Control).get_global_rect()
		if r.size.x >= 8 and r.size.y >= 8:
			acc.append(node)
	for child in node.get_children():
		_tappable(child, acc)


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


func _changed(a: Image, b: Image, rect: Rect2) -> int:
	var px := Rect2i(rect.grow(8.0).position.floor(), rect.grow(8.0).size.ceil())
	px = px.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	var n := 0
	for y in range(px.position.y, px.end.y):
		for x in range(px.position.x, px.end.x):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n


func _send(pos: Vector2, pressed: Variant) -> void:
	var ev: InputEvent
	if pressed == null:
		ev = InputEventMouseMotion.new()
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
	var w := root.get_final_transform() * pos
	ev.position = w
	ev.global_position = w
	Input.parse_input_event(ev)


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _reveal(c: Control) -> void:
	var p := c.get_parent()
	while p and not (p is ScrollContainer):
		p = p.get_parent()
	if p:
		(p as ScrollContainer).ensure_control_visible(c)
		for i in 3:
			await process_frame


func _label(c: Control) -> String:
	return "%s %s" % [c.name, str(c.get("text")).replace("\n", " ").left(30)]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var limit := int(args[0]) if args.size() > 0 else 80
	_wipe_saves()
	app = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(app)
	await _wait_ms(1500)
	var slug := ProjectSettings.globalize_path("res://").trim_suffix("/").get_file()
	var answered := 0
	var tested := 0
	var silent: PackedStringArray = []
	var busy: PackedStringArray = []
	var index := 0
	while tested < limit:
		var controls: Array = []
		_tappable(app, controls)
		if index >= controls.size():
			break
		var c: Control = controls[index]
		index += 1
		await _reveal(c)
		var rect := c.get_global_rect()
		if not root.get_visible_rect().encloses(rect):
			continue
		var pos := rect.get_center()
		_send(pos, null)
		await _wait_ms(400)
		var still_a: Image = await _grab()
		await _wait_ms(100)
		var still_b: Image = await _grab()
		var idle := _changed(still_a, still_b, rect)
		if idle >= MIN_CHANGED:
			# An effect from the previous tap (a row sweep, a solve burst) may still be running.
			await _wait_ms(1500)
			still_a = await _grab()
			await _wait_ms(100)
			still_b = await _grab()
			idle = _changed(still_a, still_b, rect)
		var t0 := Time.get_ticks_msec()
		_send(pos, true)
		var n := 0
		var released := false
		while Time.get_ticks_msec() - t0 < 100:
			if not released and Time.get_ticks_msec() - t0 >= 50:
				_send(pos, false)
				released = true
			var frame: Image = await _grab()
			n = maxi(n, _changed(still_b, frame, rect))
		if not released:
			_send(pos, false)
		tested += 1
		if idle >= MIN_CHANGED:
			busy.append(_label(c))
		elif n >= MIN_CHANGED:
			answered += 1
		else:
			silent.append(_label(c))
		await _wait_ms(300)
	print("TAP %s controls=%d answered=%d silent=%d busy=%d" % [slug, tested, answered, silent.size(), busy.size()])
	for s in silent:
		print("SILENT " + s)
	for s in busy:
		print("BUSY " + s)
	_wipe_saves()
	quit(0)
