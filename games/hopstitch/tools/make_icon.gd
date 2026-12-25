extends SceneTree
## Draws the launcher art with the game's own painters (Godot 4.7.2, needs a window):
##   Godot --path games/hopstitch --windowed --resolution 200x200 --script res://tools/make_icon.gd
##   icon.png     1024 x 1024, no transparency
##   icon_bg.png  432 x 432 adaptive background (solid felt)
##   icon_fg.png  432 x 432 adaptive foreground, artwork inside the central 66%
## Motif: a pearl button caught mid hop over a brass one, the hop sewn in running stitch.

const Sewn = preload("res://scripts/sewn.gd")
const Palette = preload("res://scripts/palette.gd")


class Art:
	extends Control
	var span := 1.0  # share of the canvas the motif fills
	var ground := true

	func _draw() -> void:
		var s := size.x
		var c := size / 2.0
		var u := s * span
		if ground:
			draw_rect(Rect2(Vector2.ZERO, size), Palette.DAY["felt"])
			var arm := PackedVector2Array()
			for i in 6:
				arm.append(c + Vector2.from_angle(PI / 2.0 + i * PI / 3.0) * s * 0.66)
				arm.append(c + Vector2.from_angle(PI / 2.0 + (i + 0.5) * PI / 3.0) * s * 0.66 / sqrt(3.0))
			draw_colored_polygon(arm, Palette.DAY["nap"])
			for i in 12:
				_stitches(arm[i], arm[(i + 1) % 12], Palette.DAY["eyelet"], s * 0.012, s * 0.055)
		var from := c + Vector2(-0.33, 0.22) * u
		var to := c + Vector2(0.2, -0.12) * u
		var over := c + Vector2(-0.02, 0.24) * u
		draw_circle(from, u * 0.085, Palette.DAY["hole"], true, -1.0, true)
		draw_arc(from, u * 0.095, 0, TAU, 64, Palette.DAY["lit"], u * 0.028, true)
		Sewn.button(self, over + Vector2(0.03, 0.0) * u, u * 0.145, 1)
		var bend := c + Vector2(-0.3, -0.34) * u
		var pts := PackedVector2Array()
		for i in 41:
			var t := i / 40.0
			pts.append(from.lerp(bend, t).lerp(bend.lerp(to, t), t))
		var run := 0.0
		for i in 40:
			var d := pts[i].distance_to(pts[i + 1])
			if fmod(run, u * 0.12) < u * 0.08:
				draw_line(pts[i], pts[i + 1], Palette.DAY["lit"], u * 0.036, true)
				draw_circle(pts[i], u * 0.018, Palette.DAY["lit"], true, -1.0, true)
				draw_circle(pts[i + 1], u * 0.018, Palette.DAY["lit"], true, -1.0, true)
			run += d
		Sewn.button(self, to, u * 0.27, 0, 1.0, 0.25)

	func _stitches(a: Vector2, b: Vector2, colour: Color, w: float, step: float) -> void:
		var n := roundi(a.distance_to(b) / step)
		for i in n:
			draw_line(a.lerp(b, (i + 0.2) / n), a.lerp(b, (i + 0.8) / n), Color(colour, 0.7), w, true)


func _initialize() -> void:
	call_deferred("_run")


func _render(px: int, span: float, ground: bool) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px) * 2
	vp.transparent_bg = not ground
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var art := Art.new()
	art.span = span
	art.ground = ground
	art.size = Vector2(px, px) * 2.0
	vp.add_child(art)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	vp.queue_free()
	return img


func _run() -> void:
	var icon: Image = await _render(1024, 1.0, true)
	icon.convert(Image.FORMAT_RGB8)
	icon.save_png("res://icon.png")
	(await _render(432, 0.66, false) as Image).save_png("res://icon_fg.png")
	var flat := Image.create(432, 432, false, Image.FORMAT_RGB8)
	flat.fill(Palette.DAY["felt"])
	flat.save_png("res://icon_bg.png")
	quit()
