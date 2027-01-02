extends RefCounted
## Vendored from shared/parlor-kit — parlor-kit v1 (2026-12-01). Edit there, then run tools/sync_parlor_kit.py.
## Identity helpers: fonts, surfaces and paper grain built from a game's own tokens.
## Pure construction helpers; no global state. Each game owns its palette and type.
##
##   const Look = preload("res://scripts/kit/skin.gd")
##   var serif := Look.font("res://fonts/Fraunces-Variable.ttf", 600, {"opsz": 72, "SOFT": 50})
##   var score := Look.font(path, 700, {}, {"lnum": 1, "tnum": 1})
##   card.add_theme_stylebox_override("panel", Look.box(PAPER, 14, INK, 1, Color(0,0,0,.12), 10, Vector2(0,4)))


## A variable font at a fixed weight/axes. Variable files otherwise default to
## their own non-400 weight, so always pin "wght". Missing files fall back to the
## engine default font so a broken import never blanks the UI.
static func font(path: String, weight: int = 400, axes: Dictionary = {}, features: Dictionary = {}) -> Font:
	if not ResourceLoader.exists(path):
		push_warning("Skin: missing font " + path)
		return ThemeDB.fallback_font
	var base: Font = load(path)
	var fv := FontVariation.new()
	fv.base_font = base
	var ts := TextServerManager.get_primary_interface()
	var coords := {ts.name_to_tag("wght"): weight}
	for k in axes:
		coords[ts.name_to_tag(String(k))] = axes[k]
	fv.variation_opentype = coords
	# e.g. {"lnum": 1, "tnum": 1}: lining, tabular figures for scores (old-style 0 reads as "o")
	var feats := {}
	for k in features:
		feats[ts.name_to_tag(String(k))] = features[k]
	fv.opentype_features = feats
	return fv


## Rounded surface with optional hairline border and soft drop shadow.
static func box(fill: Color, radius: int = 12, edge: Color = Color(0, 0, 0, 0), edge_w: int = 0,
		shadow: Color = Color(0, 0, 0, 0), shadow_size: int = 0, shadow_off: Vector2 = Vector2.ZERO,
		pad: Vector4 = Vector4(12, 8, 12, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.border_color = edge
	s.set_border_width_all(edge_w)
	s.shadow_color = shadow
	s.shadow_size = shadow_size
	s.shadow_offset = shadow_off
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	s.anti_aliasing = true
	s.corner_detail = 6
	return s


## Same surface with a thicker bottom edge: reads as a pressable, physical key.
static func key(fill: Color, radius: int, edge: Color, lip: int = 3) -> StyleBoxFlat:
	var s := box(fill, radius, edge, 1)
	s.border_width_bottom = lip
	return s


## Applies one look to every Button state. `states` keys: normal, hover, pressed,
## disabled, focus (StyleBox); ink / ink_disabled (Color).
static func dress(b: BaseButton, states: Dictionary, f: Font = null, size: int = 0) -> void:
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		if states.has(k):
			b.add_theme_stylebox_override(k, states[k])
	if not states.has("hover_pressed") and states.has("pressed"):
		b.add_theme_stylebox_override("hover_pressed", states["pressed"])
	if states.has("ink"):
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, states["ink"])
	if states.has("ink_disabled"):
		b.add_theme_color_override("font_disabled_color", states["ink_disabled"])
	if f != null:
		b.add_theme_font_override("font", f)
	if size > 0:
		b.add_theme_font_size_override("font_size", size)


## A visible keyboard/switch focus ring that never relies on color alone (2 px ring + offset).
static func focus_ring(color: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = color
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius + 3)
	s.expand_margin_left = 3
	s.expand_margin_right = 3
	s.expand_margin_top = 3
	s.expand_margin_bottom = 3
	return s


static func label(parent: Node, text: String, f: Font, size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(l)
	return l


## Deterministic paper/felt grain: low-contrast value noise tinted by `tint`.
## Kept tiny (tiles) so it costs almost nothing and never competes with content.
static func grain(tint: Color, strength: float = 0.05, size: int = 128, seed_value: int = 7) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in size:
		for x in size:
			var v := rng.randf()
			var a := strength * (0.35 + 0.65 * v * v)
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, a))
	return ImageTexture.create_from_image(img)


## Full-rect TextureRect tiling `tex` (mouse-transparent), for paper/felt texture.
static func texture_layer(parent: Node, tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


## WCAG relative-luminance contrast ratio (for tests and token checks).
static func contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _lum(c: Color) -> float:
	var ch := func(v: float) -> float:
		return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)


## Anti-aliased pill switch textures so CheckButtons read on any palette (the engine
## default track is white-on-white on light themes). Apply BEFORE Feedback.attach_toggles,
## which duplicates the anchor switch (overrides included), and AFTER setting font_color:
## the label then keeps that ink in every state.
static func dress_switch(cb: CheckButton, on: Color, off: Color, knob: Color = Color.WHITE) -> void:
	_ink_every_state(cb)
	var t_on := _switch_tex(on, knob, true)
	var t_off := _switch_tex(off, knob, false)
	for k in ["checked", "checked_mirrored"]:
		cb.add_theme_icon_override(k, t_on)
	for k in ["unchecked", "unchecked_mirrored"]:
		cb.add_theme_icon_override(k, t_off)
	for k in ["checked_disabled", "checked_disabled_mirrored"]:
		cb.add_theme_icon_override(k, _switch_tex(on.lerp(off, 0.6), knob, true))
	for k in ["unchecked_disabled", "unchecked_disabled_mirrored"]:
		cb.add_theme_icon_override(k, _switch_tex(off.lightened(0.3), knob, false))


## A switch that is on, hovered or focused draws its label in another theme colour. Those fall
## back to the engine's near-white, which vanishes on a light sheet. States a game set stay.
static func _ink_every_state(cb: CheckButton) -> void:
	if not cb.has_theme_color_override("font_color"):
		return
	var ink := cb.get_theme_color("font_color")
	for state in ["font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		if not cb.has_theme_color_override(state):
			cb.add_theme_color_override(state, ink)


static func _switch_tex(track: Color, knob: Color, is_on: bool) -> ImageTexture:
	var w := 56
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := h / 2.0
	var kc := Vector2(w - r if is_on else r, r)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, r, w - r)
			var d_track := p.distance_to(Vector2(cx, r)) - r
			var a_track := clampf(0.5 - d_track, 0.0, 1.0)
			var d_knob := p.distance_to(kc) - (r - 4.0)
			var a_knob := clampf(0.5 - d_knob, 0.0, 1.0)
			var c := Color(track, track.a * a_track)
			c = c.blend(Color(knob, a_knob))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
