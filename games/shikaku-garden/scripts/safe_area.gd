extends RefCounted
## Keeps a full-screen control inside the device safe area (notch, Dynamic
## Island, rounded corners, home indicator). The background stays full-bleed;
## only the content control is inset. Re-applied whenever the window resizes.


## Safe-area insets in canvas units: {left, top, right, bottom}. Zero when the
## platform reports no safe area (desktop, headless tests).
static func insets(viewport: Viewport) -> Dictionary:
	var out := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if viewport == null or DisplayServer.get_name() == "headless":
		return out
	# Only a real window can sit under a notch. Offscreen captures render the scene in a
	# SubViewport, where the desktop display's safe area does not apply.
	if not (viewport is Window):
		return out
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win: Vector2i = DisplayServer.window_get_size()
	if safe.size.x <= 0 or safe.size.y <= 0 or win.x <= 0 or win.y <= 0:
		return out
	var xf: Transform2D = viewport.get_final_transform()
	return compute(Rect2(safe), xf.origin, xf.get_scale(), viewport.get_visible_rect().size)


## Pure inset math: safe rect in window pixels, canvas-to-window origin and
## scale, visible canvas size. Kept separate so tests can cover real devices.
static func compute(safe: Rect2, origin: Vector2, scale: Vector2, vis: Vector2) -> Dictionary:
	var out := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if scale.x <= 0.0 or scale.y <= 0.0 or safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return out
	var far: Vector2 = origin + vis * scale
	out["left"] = maxf(0.0, (safe.position.x - origin.x) / scale.x)
	out["top"] = maxf(0.0, (safe.position.y - origin.y) / scale.y)
	out["right"] = maxf(0.0, (far.x - safe.end.x) / scale.x)
	out["bottom"] = maxf(0.0, (far.y - safe.end.y) / scale.y)
	return out


static func apply(control: Control) -> void:
	if control == null or not control.is_inside_tree():
		return
	var i: Dictionary = insets(control.get_viewport())
	control.offset_left = i["left"]
	control.offset_top = i["top"]
	control.offset_right = -i["right"]
	control.offset_bottom = -i["bottom"]


## Call once after the control is anchored full-rect; waits for the tree if needed.
static func attach(control: Control) -> void:
	if control == null:
		return
	if not control.is_inside_tree():
		control.tree_entered.connect(attach.bind(control), CONNECT_ONE_SHOT)
		return
	apply(control)
	if control.has_meta(&"safe_area"):
		return
	control.set_meta(&"safe_area", true)
	# Godot ignores bound arguments when it compares callables, so apply.bind() would connect
	# only the first screen. Each control gets a function of its own, gone when it leaves.
	var viewport := control.get_viewport()
	var cb := func() -> void: apply(control)
	viewport.size_changed.connect(cb)
	control.tree_exiting.connect(func() -> void:
		viewport.size_changed.disconnect(cb)
		control.remove_meta(&"safe_area"), CONNECT_ONE_SHOT)
