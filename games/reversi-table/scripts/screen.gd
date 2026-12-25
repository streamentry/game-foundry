extends RefCounted
## Taking the built screen down for a rebuild (another language), and small layout parts.


## Removes everything main.gd built. Returns null, the new value for the caller's board view.
static func clear(host: Control, board_view) -> Control:
	if board_view != null:
		board_view.finish_playback()
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls, and those connections outlive them.
	var resized := host.get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if typeof(arg) != TYPE_OBJECT:
				continue
			if not is_instance_valid(arg) or arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for c in gone:
		host.remove_child(c)
		c.queue_free()
	return null


## Free height that a column shares out.
static func gap() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
