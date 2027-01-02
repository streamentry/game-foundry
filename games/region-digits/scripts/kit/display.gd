extends RefCounted
## Vendored from shared/parlor-kit — parlor-kit v1 (2026-12-01). Edit there, then run tools/sync_parlor_kit.py.
## Larger text and High contrast (QA checklist U4, U7, X4), shared by every game.
##
## Both are player settings saved in user://display.json and applied to the
## whole scene, including controls the game builds later (new boards):
##   Larger text   - every text control's font size x1.25.
##   High contrast - text becomes white or near-black, whichever is stronger
##                   against the surface behind it; if that is still under 7:1,
##                   the surface itself is darkened or lightened until it is.
## Turning a setting off restores the design's own sizes and colours.
## contrast_failures() is the measuring tool the contrast test uses.

const PATH := "user://display.json"
const LARGE_SCALE := 1.25
const HIGH_TARGET := 7.0
const DARK_INK := Color("#0B0B0F")
const LIGHT_INK := Color("#FFFFFF")

static var large_text := false
static var high_contrast := false
static var _loaded := false
static var _root: Node = null
static var _texture_avg := {}


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return
	if typeof(data.get("large_text")) == TYPE_BOOL:
		large_text = data["large_text"]
	if typeof(data.get("high_contrast")) == TYPE_BOOL:
		high_contrast = data["high_contrast"]


static func save_settings() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Display settings could not be saved: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"large_text": large_text, "high_contrast": high_contrast}))


static func set_large_text(on: bool) -> void:
	load_settings()
	large_text = on
	save_settings()
	if is_instance_valid(_root):
		apply(_root)


static func set_high_contrast(on: bool) -> void:
	load_settings()
	high_contrast = on
	save_settings()
	if is_instance_valid(_root):
		apply(_root)


static func clear_saved() -> void:
	large_text = false
	high_contrast = false
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Adds "Larger text" and "High contrast" switches after `anchor` (a toggle the
## game already shows, copied for its look), applies saved settings to `root`
## and keeps applying them to controls added later.
static func attach_toggles(root: Node, anchor: BaseButton) -> Array:
	load_settings()
	var made: Array = []
	if anchor == null or not root.is_inside_tree():
		return made
	var parent := anchor.get_parent()
	var after: Node = anchor
	var specs := [
		["Larger text", large_text, "Makes all text a quarter larger.", set_large_text, "DisplayLargeTextToggle"],
		["High contrast", high_contrast, "Uses the strongest text colours for easier reading.", set_high_contrast, "DisplayHighContrastToggle"],
	]
	for spec in specs:
		var button := anchor.duplicate(0) as BaseButton
		button.name = spec[4]
		button.text = spec[0]
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
		button.set_pressed_no_signal(spec[1])
		button.accessibility_name = spec[0]
		button.accessibility_description = spec[2]
		for connection in button.toggled.get_connections():
			button.toggled.disconnect(connection["callable"])
		button.toggled.connect(spec[3])
		parent.add_child(button)
		parent.move_child(button, after.get_index() + 1)
		after = button
		made.append(button)
	for node in root.find_children("*", "BaseButton", true, false):
		if (node as BaseButton).toggle_mode:
			match_pressed_ink(node as BaseButton)
			# Every switch gets a full 44 pt touch target (QA U3).
			(node as BaseButton).custom_minimum_size.y = maxf((node as BaseButton).custom_minimum_size.y, 44.0)
	watch(root)
	return made


## A switch that is on draws its label with font_pressed_color. Games usually
## style only font_color, so the engine default (white) would show on light
## themes. Give pressed states the switch's own ink.
static func match_pressed_ink(button: BaseButton) -> void:
	var ink := button.get_theme_color(&"font_color")
	for item in [&"font_pressed_color", &"font_hover_pressed_color"]:
		if not button.has_theme_color_override(item):
			button.add_theme_color_override(item, ink)


## Apply saved settings to `root` now and to every control added under it later.
static func watch(root: Node) -> void:
	load_settings()
	_root = root
	var tree := root.get_tree()
	if tree != null and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	apply(root)


static func _on_node_added(node: Node) -> void:
	if not is_instance_valid(_root) or not (node is Control) or not _is_text(node):
		return
	if _root == node or _root.is_ancestor_of(node):
		(func() -> void:
			if is_instance_valid(node) and node.is_inside_tree():
				_apply_one(node as Control)).call_deferred()


static func apply(root: Node) -> void:
	for node in root.find_children("*", "Control", true, false):
		if _is_text(node):
			_apply_one(node as Control)


static func _is_text(node: Node) -> bool:
	return node is Label or node is BaseButton or node is LineEdit or node is TextEdit \
		or node is RichTextLabel


static func _size_item(control: Control) -> StringName:
	return &"normal_font_size" if control is RichTextLabel else &"font_size"


static func _apply_one(control: Control) -> void:
	var item := _size_item(control)
	if not control.has_meta(&"_display_px"):
		control.set_meta(&"_display_px", control.get_theme_font_size(item))
	var base: int = int(control.get_meta(&"_display_px"))
	var px: int = int(round(base * LARGE_SCALE)) if large_text else base
	if control.get_theme_font_size(item) != px:
		control.add_theme_font_size_override(item, px)
	_apply_contrast(control)


const _COLOR_ITEMS := [&"font_color", &"font_hover_color", &"font_pressed_color",
	&"font_focus_color", &"font_hover_pressed_color", &"default_color"]
const _BOX_ITEMS := [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"panel"]


static func _apply_contrast(control: Control) -> void:
	if high_contrast:
		if not control.has_meta(&"_display_colors"):
			var saved := {}
			for item in _COLOR_ITEMS:
				saved[item] = control.get_theme_color(item) if control.has_theme_color_override(item) else null
			control.set_meta(&"_display_colors", saved)
		var bg := background(control)
		var ink := LIGHT_INK if ratio(LIGHT_INK, bg) >= ratio(DARK_INK, bg) else DARK_INK
		for item in _COLOR_ITEMS:
			control.add_theme_color_override(item, ink)
		if ratio(ink, bg) < HIGH_TARGET:
			_strengthen_surface(control, ink)
	elif control.has_meta(&"_display_colors"):
		var saved: Dictionary = control.get_meta(&"_display_colors")
		for item in saved:
			if saved[item] == null:
				control.remove_theme_color_override(item)
			else:
				control.add_theme_color_override(item, saved[item])
		control.remove_meta(&"_display_colors")
		_restore_surface(control)


## Darken (for light ink) or lighten (for dark ink) the nearest surface the text
## sits on (a StyleBoxFlat, ColorRect or TextureRect) until the pair reaches the target.
static func _strengthen_surface(control: Control, ink: Color) -> void:
	var owner := _surface_owner(control)
	if owner == null:
		return
	var shift := func(color: Color) -> Color:
		for step in range(14):
			if ratio(ink, Color(color, 1.0)) >= HIGH_TARGET:
				break
			color = color.darkened(0.2) if ink == LIGHT_INK else color.lightened(0.2)
		return color
	if owner is ColorRect:
		if not owner.has_meta(&"_display_rect"):
			owner.set_meta(&"_display_rect", (owner as ColorRect).color)
		(owner as ColorRect).color = shift.call((owner as ColorRect).color)
		return
	if owner is TextureRect:
		if not owner.has_meta(&"_display_rect"):
			owner.set_meta(&"_display_rect", owner.self_modulate)
		var avg := _average(owner as TextureRect)
		var target: Color = shift.call(Color(avg.r * owner.self_modulate.r, avg.g * owner.self_modulate.g, avg.b * owner.self_modulate.b))
		if ink == LIGHT_INK:
			var k := clampf(_luminance(target) / maxf(_luminance(avg), 0.0001), 0.0, 1.0)
			owner.self_modulate = Color(sqrt(k), sqrt(k), sqrt(k), owner.self_modulate.a)
		return
	if not owner.has_meta(&"_display_boxes"):
		var saved := {}
		for item in _BOX_ITEMS:
			saved[item] = owner.get_theme_stylebox(item) if owner.has_theme_stylebox_override(item) else null
		owner.set_meta(&"_display_boxes", saved)
	for item in _BOX_ITEMS:
		if not owner.has_theme_stylebox(item):
			continue
		var box := owner.get_theme_stylebox(item)
		if not (box is StyleBoxFlat):
			continue
		var flat := (box as StyleBoxFlat).duplicate() as StyleBoxFlat
		var color: Color = shift.call(flat.bg_color)
		flat.bg_color = Color(color, maxf(color.a, 0.95))
		owner.add_theme_stylebox_override(item, flat)


static func _restore_surface(control: Control) -> void:
	for pair in _layers(control):
		var owner: Control = pair[0]
		if owner.has_meta(&"_display_rect"):
			if owner is ColorRect:
				(owner as ColorRect).color = owner.get_meta(&"_display_rect")
			else:
				owner.self_modulate = owner.get_meta(&"_display_rect")
			owner.remove_meta(&"_display_rect")
		if owner.has_meta(&"_display_boxes"):
			var saved: Dictionary = owner.get_meta(&"_display_boxes")
			for item in saved:
				if saved[item] == null:
					owner.remove_theme_stylebox_override(item)
				else:
					owner.add_theme_stylebox_override(item, saved[item])
			owner.remove_meta(&"_display_boxes")


## The nearest control that paints the surface under `control`.
static func _surface_owner(control: Control) -> Control:
	var layers := _layers(control)
	return null if layers.is_empty() else layers[0][0]


static func _own_flat(control: Control) -> StyleBoxFlat:
	var item := &"normal" if control is BaseButton else &"panel"
	if control is BaseButton and (control as BaseButton).toggle_mode and (control as BaseButton).button_pressed:
		item = &"pressed"
	if not control.has_theme_stylebox(item):
		return null
	var box := control.get_theme_stylebox(item)
	return box as StyleBoxFlat if box is StyleBoxFlat else null


## Painted layers behind a control, nearest first, as [control, colour] pairs,
## down to the first opaque one. Looks at the control, its ancestors, and backdrop
## siblings drawn before each of them (a full-screen ColorRect added before the
## scroll view, for example).
static func _layers(control: Control) -> Array:
	var layers: Array = []
	var center := control.get_global_rect().get_center()
	var node: Node = control
	while node != null:
		if node is Control:
			var c := _own_surface(node as Control)
			if c.a > 0.0:
				layers.append([node, c])
				if c.a >= 0.99:
					return layers
		var parent := node.get_parent()
		if parent != null:
			for i in range(node.get_index() - 1, -1, -1):
				var sib := parent.get_child(i)
				if not (sib is Control) or not (sib as Control).is_visible_in_tree():
					continue
				if not (sib is ColorRect or sib is TextureRect or sib is Panel or sib is PanelContainer):
					continue
				var sc := sib as Control
				var full := sc.anchor_left == 0.0 and sc.anchor_top == 0.0 and sc.anchor_right == 1.0 and sc.anchor_bottom == 1.0
				if not full and not sc.get_global_rect().has_point(center):
					continue
				var c2 := _own_surface(sc)
				if c2.a > 0.0:
					layers.append([sc, c2])
					if c2.a >= 0.99:
						return layers
		node = parent
	return layers


## Colour of the surface behind a control, blending translucent layers.
static func background(control: Control) -> Color:
	var layers: Array[Color] = []
	for pair in _layers(control):
		layers.append(pair[1])
	var base: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color(0.3, 0.3, 0.3))
	base.a = 1.0
	for i in range(layers.size() - 1, -1, -1):
		base = _over(layers[i], base)
	return base


static func _own_surface(control: Control) -> Color:
	if control is ColorRect:
		return (control as ColorRect).color
	if control is TextureRect and (control as TextureRect).texture != null:
		return _average(control as TextureRect)
	var flat := _own_flat(control)
	if flat != null and not (control is Label):
		return flat.bg_color
	return Color(0, 0, 0, 0)


static func _average(rect: TextureRect) -> Color:
	var tex := rect.texture
	var key := tex.get_instance_id()
	if _texture_avg.has(key):
		return _texture_avg[key]
	var avg := Color(0, 0, 0, 0)
	var image: Image = tex.get_image() if tex.has_method("get_image") else null
	if image != null and not image.is_empty():
		if image.is_compressed():
			image.decompress()
		var small := image.duplicate() as Image
		small.resize(8, 8, Image.INTERPOLATE_BILINEAR)
		var sum := Vector4.ZERO
		for y in range(8):
			for x in range(8):
				var p := small.get_pixel(x, y)
				sum += Vector4(p.r, p.g, p.b, p.a)
		sum /= 64.0
		avg = Color(sum.x, sum.y, sum.z, sum.w)
	_texture_avg[key] = avg
	return avg


static func _over(top: Color, bottom: Color) -> Color:
	var a := clampf(top.a, 0.0, 1.0)
	return Color(top.r * a + bottom.r * (1.0 - a), top.g * a + bottom.g * (1.0 - a),
		top.b * a + bottom.b * (1.0 - a), 1.0)


static func _luminance(c: Color) -> float:
	var ch := func(v: float) -> float:
		return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)


## WCAG contrast ratio between two opaque colours.
static func ratio(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _ink(control: Control) -> Color:
	if control is RichTextLabel:
		return control.get_theme_color(&"default_color")
	if control is BaseButton and (control as BaseButton).toggle_mode and (control as BaseButton).button_pressed \
			and control.has_theme_color(&"font_pressed_color"):
		return control.get_theme_color(&"font_pressed_color")
	return control.get_theme_color(&"font_color")


## Visible, enabled text controls whose ink/surface contrast is below target.
static func contrast_failures(root: Node, normal: float, large: float) -> Array[String]:
	var out: Array[String] = []
	for node in root.find_children("*", "Control", true, false):
		if not _is_text(node) or not (node as Control).is_visible_in_tree():
			continue
		var control := node as Control
		var text := str(control.get("text")) if control.get("text") != null else ""
		if text.strip_edges().is_empty():
			continue
		if control is BaseButton and (control as BaseButton).disabled:
			continue   # WCAG 1.4.3 exempts inactive controls
		var bg := background(control)
		var ink := _over(_ink(control), bg)
		var need := large if control.get_theme_font_size(_size_item(control)) >= 24 else normal
		var r := ratio(ink, bg)
		if r + 0.005 < need:
			out.append("%s \"%s\" %.2f:1" % [control.get_class(), text.left(28), r])
	return out
