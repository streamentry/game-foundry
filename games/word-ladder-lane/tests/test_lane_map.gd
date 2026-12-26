extends SceneTree
## The journey lane: 200 stones on 20 planks at four widths, the state of each stone, taps,
## text contrast, focus order, a second show with no new nodes, and right-to-left stone order.
const LaneMap = preload("res://scripts/lane_map.gd")
const BestClimbs = preload("res://scripts/best_climbs.gd")
const UNLOCKED := 37
const CURRENT := 36
const WIDTHS := [330, 375, 414, 560]
var checks := 0
var failures := 0
var solved := {}
var pars := PackedInt32Array()
var map: LaneMap


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


static func _par(index: int) -> int:
	if index < 4:
		return 2
	if index < 45:
		return 3
	if index < 105:
		return 4
	if index < 160:
		return 5
	return 6


func _best_for(index: int) -> int:
	return _par(index) if index % 3 == 0 else _par(index) + 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	BestClimbs.clear_all()
	for i in CURRENT:
		if i % 4 != 3:
			solved[str(i)] = true
	for i in 200:
		pars.append(_par(i))
	map = LaneMap.new()
	get_root().add_child(map)
	for width in WIDTHS:
		await _width_check(width)
	await _states()
	await _taps()
	await _contrast()
	await _rtl()
	map.queue_free()
	BestClimbs.clear_all()
	print("Lane map: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _show() -> void:
	map.show_map(CURRENT, UNLOCKED, 200, solved, pars, Callable(self, "_best_for"))


func _stone_map() -> Dictionary:
	var by := {}
	for node in map.find_children("*", "Button", true, false):
		by[int((node as Button).text)] = node
	return by


func _width_check(width: int) -> void:
	map.custom_minimum_size = Vector2(width, 0)
	_show()
	await _frames(3)
	var frame := map.get_global_rect()
	var stones := _stone_map()
	var rects: Array[Rect2] = []
	var big := true
	var inside := true
	for number in range(1, 201):
		var rect: Rect2 = stones[number].get_global_rect()
		rects.append(rect)
		big = big and rect.size.x >= 48.0 and rect.size.y >= 48.0
		inside = inside and rect.position.x >= frame.position.x and rect.end.x <= frame.end.x
	expect(stones.size() == 200, "%d px: 200 stones (got %d)" % [width, stones.size()])
	expect(big, "%d px: every stone is at least 48 px" % width)
	expect(inside, "%d px: every stone is inside the width" % width)
	expect(frame.size.x >= width, "%d px: the map is at least that wide" % width)
	var overlaps := 0
	for a in rects.size():
		for b in range(a + 1, rects.size()):
			if rects[a].intersects(rects[b]):
				overlaps += 1
	expect(overlaps == 0, "%d px: no two stones overlap (%d pairs)" % [width, overlaps])
	var planks := map.find_children("*", "PanelContainer", true, false)
	expect(planks.size() == 20, "%d px: 20 planks (got %d)" % [width, planks.size()])


func _states() -> void:
	_show()
	await _frames(2)
	var stones := _stone_map()
	var stars := 0
	var ticks := 0
	var bad := []
	for i in 200:
		var stone: Button = stones[i + 1]
		var kind = stone.get_child(0).get("kind")
		var label_name := "Ladder %d" % (i + 1)
		if i >= UNLOCKED:
			if not (stone.disabled and stone.accessibility_name == label_name + ", not open yet" and kind == ""):
				bad.append(i + 1)
		elif solved.has(str(i)) and i % 3 == 0:
			stars += 1
			if not (kind == "star" and stone.accessibility_name == label_name + ", shortest climb" and not stone.disabled):
				bad.append(i + 1)
		elif solved.has(str(i)):
			ticks += 1
			if not (kind == "tick" and stone.accessibility_name == label_name + ", climbed" and not stone.disabled):
				bad.append(i + 1)
		elif not (kind == "" and stone.accessibility_name == label_name and not stone.disabled):
			bad.append(i + 1)
	expect(bad.is_empty(), "every stone shows its state; wrong: %s" % str(bad.slice(0, 8)))
	expect(stars > 0 and ticks > 0, "the save has stars (%d) and ticks (%d)" % [stars, ticks])
	var current := stones[CURRENT + 1] as Button
	expect(current.accessibility_description == "You are here", "the current stone says You are here")
	expect(current.get_theme_stylebox("normal").get("border_width_left") == 4, "the current stone has a 4 px ring")
	expect(current.size.x > 52.0, "the current stone is a little bigger")
	expect(map.current_button() == current, "current_button() is the current stone")
	expect((stones[UNLOCKED + 1] as Button).get_theme_stylebox("disabled").get("border_width_left") == 1, "the first closed stone has a thin edge")
	var plank_texts := []
	for node in map.find_children("*", "Label", true, false):
		plank_texts.append(node.text)
	expect(plank_texts.has("8 of 10") and plank_texts.has("7 of 10") and plank_texts.has("0 of 10"), "planks show how many ladders are climbed, out of ten")
	expect(plank_texts.has("Cart Track") and plank_texts.has("Dawn Ridge"), "planks carry the chapter names")


func _taps() -> void:
	var got: Array[int] = []
	var listener := func(index: int) -> void: got.append(index)
	map.ladder_chosen.connect(listener)
	for stone in _stone_map().values():
		stone.pressed.emit()
	map.ladder_chosen.disconnect(listener)
	got.sort()
	var open := []
	for i in UNLOCKED:
		open.append(i)
	expect(got == open, "only the %d open ladders emit ladder_chosen, once each with the right index (got %d)" % [UNLOCKED, got.size()])
	var before := map.find_children("*", "", true, false).size()
	map.show_map(10, UNLOCKED, 200, {}, pars, Callable(self, "_best_for"))
	map.show_map(CURRENT, UNLOCKED, 200, solved, pars, Callable(self, "_best_for"))
	await _frames(1)
	expect(map.find_children("*", "", true, false).size() == before, "a second show_map creates no new nodes")
	expect(_linked_open_stones() == UNLOCKED, "arrow keys reach every open stone (reached %d)" % _linked_open_stones())


## Breadth-first walk over the arrow-key links, starting from the first stone.
func _linked_open_stones() -> int:
	var stones := _stone_map()
	var seen := {1: true}
	var queue := [stones[1]]
	while not queue.is_empty():
		var stone: Button = queue.pop_front()
		for side in ["focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom"]:
			var path: NodePath = stone.get(side)
			var next := stone.get_node_or_null(path) as Button
			if next != null and not next.disabled and not seen.has(int(next.text)):
				seen[int(next.text)] = true
				queue.append(next)
	return seen.size()


func _contrast() -> void:
	var worst := 99.0
	var low := []
	for label in map.find_children("*", "Label", true, false):
		var panel := _panel_of(label)
		var ratio := _ratio(label.get_theme_color("font_color"), panel.bg_color)
		worst = minf(worst, ratio)
		if ratio < 4.5:
			low.append(label.text)
		expect(label.get_theme_font_size("font_size") >= 16, "text is at least 16 px: %s" % label.text)
	for stone in _stone_map().values():
		var face: StyleBoxFlat = stone.get_theme_stylebox("disabled" if stone.disabled else "normal")
		var color: Color = stone.get_theme_color("font_disabled_color" if stone.disabled else "font_color")
		var ratio := _ratio(color, face.bg_color)
		worst = minf(worst, ratio)
		if ratio < 4.5:
			low.append(stone.text)
		expect(stone.get_theme_font_size("font_size") >= 16, "stone number is at least 16 px")
	expect(low.is_empty(), "every text is at least 4.5:1; low: %s (worst %.2f)" % [str(low.slice(0, 6)), worst])


func _panel_of(node: Node) -> StyleBoxFlat:
	var up := node.get_parent()
	while not (up is PanelContainer):
		up = up.get_parent()
	return up.get_theme_stylebox("panel") as StyleBoxFlat


static func _luminance(color: Color) -> float:
	var channels := []
	for value in [color.r, color.g, color.b]:
		channels.append(value / 12.92 if value <= 0.03928 else pow((value + 0.055) / 1.055, 2.4))
	return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


static func _ratio(a: Color, b: Color) -> float:
	var light := maxf(_luminance(a), _luminance(b))
	var dark := minf(_luminance(a), _luminance(b))
	return (light + 0.05) / (dark + 0.05)


func _rtl() -> void:
	TranslationServer.set_locale("ar")
	map.show_map(CURRENT, UNLOCKED, 200, solved, pars, Callable(self, "_best_for"))
	await _frames(3)
	var by := _stone_map()
	var ordered := true
	for number in range(1, 5):
		ordered = ordered and by[number].global_position.x < by[number + 1].global_position.x
	for number in range(6, 10):
		ordered = ordered and by[number].global_position.x > by[number + 1].global_position.x
	ordered = ordered and absf(by[5].global_position.x - by[6].global_position.x) < 1.0
	ordered = ordered and by[5].global_position.y < by[6].global_position.y
	expect(ordered, "right-to-left locale: ladders 1 to 5 run left to right, 6 to 10 back, 5 above 6")
	expect(by[1].get_parent().layout_direction == Control.LAYOUT_DIRECTION_LTR, "stone rows stay left to right")
	TranslationServer.set_locale("en")
	await _frames(2)
