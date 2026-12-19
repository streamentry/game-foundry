extends Node2D
const Crowd = preload("res://crowd.gd")
const StreetView = preload("res://render/street_view.gd")
const INK := Color("#18272e")
const Soundscape = preload("res://soundscape.gd")
const Playtest = preload("res://playtest.gd")
const LocalStore = preload("res://local_store.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const PAPER := Color("#f4e8d0")
const SAGE := Color("#b9d8aa")
const CORAL := Color("#ff7b91")
const RELEASE_HAPTIC_MS := 25
var model := Crowd.new()
var audio := Soundscape.new()
var started := false
var paused := false
var reduced_motion := false
var holding := false
var touch_index := -1
var target := Vector2.ZERO
var run_number := 0
var wave_time := 0.0
var wave_origin := Vector2.ZERO
var wave_extent := 0.0
var conversion_flash := 0.0
var notice := ""
# Controls whose font shrinks to fit translated text: control -> designed font size and width.
var fitted := {}
var fitted_text := {}
var notice_time := 0.0
var hud: Label
var prompt: Label
var modal_title: Label
var modal_body: Label
var release_button: Button
var pause_button: Button
var restart_button: Button
var pace_button: Button
var motion_button: Button
var sound_button: Button
var finish_button: Button
# Usage statistics switch in the pause menu; null in builds without telemetry config.
var stats_switch: BaseButton
var last_positions := PackedVector2Array()
var player_delta := Vector2.ZERO
var street: StreetView
var overlay: Control
var visual_time := 0.0
var playtest := Playtest.new()
var run_seed := 42
var logged_conversion := false
var logged_release := false
var logged_end := false
var store := LocalStore.new()
# Only a real game run saves to the player's file; test scripts never do.
var persist := false
var counted_walk := false
# Hatch lines drawn by the last overlay pass (read by tests).
var hatch_count := 0
# Durations of vibrations requested this session (read by tests).
var haptic_requests: Array[int] = []

func _ready() -> void:
	apply_script_fonts()
	playtest.configure(Playtest.read_settings())
	model.release_rule = playtest.release_rule()
	add_child(audio)
	persist = get_tree().current_scene == self
	if persist:
		store.load_from_disk()
		model.gentle = store.gentle
		reduced_motion = store.reduced_motion
		audio.set_enabled(store.sound)
	street = StreetView.new()
	add_child(street)
	overlay = Control.new()
	overlay.size = Vector2(720, 1280)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(draw_overlay)
	add_child(overlay)
	var title := make_label(Vector2(24, 8), Vector2(456, 52), 41, "UNFOLLOW")
	title.add_theme_color_override("font_color", PAPER)
	var location_label := make_label(Vector2(26, 60), Vector2(454, 30), 19, "BANGKOK  /  AFTER THE RAIN")
	location_label.add_theme_color_override("font_color", SAGE)
	hud = make_label(Vector2(26, 87), Vector2(454, 34), 24, "")
	prompt = make_label(Vector2(26, 1120), Vector2(668, 44), 25, "")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_button = make_button(Vector2(494, 21), Vector2(200, 92), "Pause", toggle_pause)
	release_button = make_button(Vector2(24, 1160), Vector2(672, 90), "Let go", release_group)
	modal_title = make_label(Vector2(52, 408), Vector2(616, 76), 42, "")
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_body = make_label(Vector2(70, 490), Vector2(580, 170), 28, "")
	modal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pace_button = make_button(Vector2(74, 620), Vector2(572, 86), "Pace: normal", toggle_pace)
	motion_button = make_button(Vector2(74, 718), Vector2(572, 86), "Effects: full", toggle_motion)
	sound_button = make_button(Vector2(74, 816), Vector2(572, 86), "Sound: on", toggle_sound)
	restart_button = make_button(Vector2(74, 914), Vector2(572, 86), "Walk again", restart)
	finish_button = make_button(Vector2(74, 1010), Vector2(572, 86), "End walk", finish_walk)
	stats_switch = Telemetry.switch_in(self)
	if stats_switch != null:
		place_stats_switch()
	restart()
	# Debug-only frame-time probe; the file is not exported to release builds.
	if OS.is_debug_build() and not OS.get_environment("UNFOLLOW_PERF").is_empty() and ResourceLoader.exists("res://debug/perf_probe.gd"):
		add_child(load("res://debug/perf_probe.gd").new())

## Han characters need an explicit fallback: automatic system fallback leaves
## them blank on some platforms. Japanese, Chinese and Korean draw the same
## characters differently, so the first family follows the player's language.
## PingFang is left out: macOS keeps it in a private folder Godot cannot read.
const CJK_FAMILIES := {
	"ja": ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP", "Noto Sans JP"],
	"ko": ["Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR"],
	"zh_Hant": ["Heiti TC", "Hiragino Sans GB", "STHeiti", "Noto Sans CJK TC", "Noto Sans TC", "Droid Sans Fallback"],
	"zh": ["Heiti SC", "Hiragino Sans GB", "STHeiti", "Noto Sans CJK SC", "Noto Sans SC", "Droid Sans Fallback"],
}

## iOS gives Godot no readable Chinese font, so the game bundles Noto Sans SC/TC
## (SIL OFL, theme/fonts/OFL.txt), cut down by tools/make_cjk_fonts.py to the
## characters its Chinese text uses.
const BUNDLED_CJK := {
	"zh": "res://theme/fonts/NotoSansSC-UNFOLLOW.ttf",
	"zh_Hant": "res://theme/fonts/NotoSansTC-UNFOLLOW.ttf",
}

static func cjk_key(locale: String) -> String:
	if locale.begins_with("ja"):
		return "ja"
	if locale.begins_with("ko"):
		return "ko"
	if locale.begins_with("zh_Hant") or locale in ["zh_TW", "zh_HK", "zh_MO"]:
		return "zh_Hant"
	return "zh"

func apply_script_fonts() -> void:
	var base := load("res://theme/system_sans.tres") as SystemFont
	if base == null:
		return
	var key := cjk_key(TranslationServer.get_locale())
	var names: Array = CJK_FAMILIES[key].duplicate()
	for other in CJK_FAMILIES:
		if other != key:
			names.append_array(CJK_FAMILIES[other])
	var cjk := SystemFont.new()
	cjk.font_names = PackedStringArray(names)
	var fallbacks: Array[Font] = [cjk]
	if TranslationServer.get_locale().begins_with("zh") and BUNDLED_CJK.has(key):
		fallbacks.push_front(load(BUNDLED_CJK[key]))
	var english := TranslationServer.get_locale().begins_with("en")
	if not english:
		fallbacks.append_array(device_fonts_for(base, fallbacks, translated_sample()))
	base.fallbacks = fallbacks
	if not english and not renders(base, translated_sample()):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")

## Godot's automatic system-font fallback draws nothing on iOS, so load the
## device fonts that cover the player's text and attach them explicitly.
## Font collections (.ttc) hold several faces; keep the face with the letter.
func device_fonts_for(base: Font, known: Array[Font], text: String) -> Array[Font]:
	var found: Array[Font] = []
	var tried := {}
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or base.has_char(c) or known.any(func(f): return f.has_char(c)) or found.any(func(f): return f.has_char(c)):
			continue
		for path in OS.get_system_font_path_for_text("sans-serif", String.chr(c)):
			if path.get_file().begins_with("LastResort") or tried.has(path):
				continue  # LastResort draws placeholder boxes, not letters
			tried[path] = true
			var probe := FontFile.new()
			if probe.load_dynamic_font(path) != OK:
				continue
			for face in probe.get_face_count():
				var font := FontFile.new()
				font.load_dynamic_font(path)
				font.set_face_index(0, face)
				if font.has_char(c):
					found.append(font)
					break
	return found

## True when the font or one of its explicit fallbacks draws every letter of
## `text`. iOS names PingFang for Chinese but Godot cannot read that file, so
## Chinese would render blank there; the caller then falls back to English.
func renders(font: Font, text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or font.has_char(c):
			continue
		if not font.fallbacks.any(func(f): return f.has_char(c)):
			return false
	# Some fonts claim a letter but draw it with no width (Sinhala on iOS):
	# real text averages well over 6 px per visible letter at 32 px.
	var visible := text.replace(" ", "").replace("\n", "").length()
	return visible == 0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x / visible > 6.0

## Every translated string, so the font check covers what the player will see.
func translated_sample() -> String:
	var table := TranslationServer.get_translation_object(TranslationServer.get_locale())
	return "" if table == null else "".join(table.get_translated_message_list())

func make_label(pos: Vector2, dimensions: Vector2, font_size: int, value: String) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	fitted[label] = {"base": font_size, "width": dimensions.x}
	label.add_theme_color_override("font_color", PAPER)
	add_child(label)
	return label

func make_button(pos: Vector2, dimensions: Vector2, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.position = pos
	button.custom_minimum_size = dimensions
	button.size = dimensions
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 31)
	fitted[button] = {"base": 31, "width": dimensions.x}
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_pressed_color", PAPER)
	button.add_theme_color_override("font_disabled_color", Color("#a6b1ae"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#344e48") if state == "normal" else Color("#45655a")
		if state == "disabled":
			box.bg_color = Color("#2c393c")
		box.set_corner_radius_all(18)
		box.set_border_width_all(2)
		box.border_color = Color("#6c8b7a")
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(action)
	add_child(button)
	return button

## Puts the usage statistics switch under Sound in the pause menu, styled like the menu
## buttons. The six rows are tightened so the last one still ends above Let go.
func place_stats_switch() -> void:
	var rows: Array = [pace_button, motion_button, sound_button, stats_switch, restart_button, finish_button]
	for i in rows.size():
		var row: Control = rows[i]
		row.position = Vector2(74, 620 + i * 88)
		row.custom_minimum_size = Vector2(572, 80)
		row.size = Vector2(572, 80)
	stats_switch.focus_mode = Control.FOCUS_NONE
	stats_switch.add_theme_font_size_override("font_size", 31)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		stats_switch.add_theme_color_override(item, PAPER)
	for state in ["normal", "hover", "pressed", "disabled"]:
		stats_switch.add_theme_stylebox_override(state, sound_button.get_theme_stylebox(state))
	fitted[stats_switch] = {"base": 31, "width": 572.0}

func restart() -> void:
	if run_number > 0 and started:
		playtest.record("replay_requested", run_seed, model.elapsed, {"after_end": model.finished()})
	run_seed = 42 + run_number
	model.reset(run_seed)
	run_number += 1
	model.populate()
	last_positions = model.positions.duplicate()
	player_delta = Vector2.ZERO
	street.reset_pose()
	visual_time = 0.0
	started = false
	paused = false
	logged_conversion = false
	logged_release = false
	logged_end = false
	counted_walk = false
	wave_time = 0.0
	conversion_flash = 0.0
	notice_time = 0.0
	audio.suspend()
	audio.started = false
	cancel_input()
	update_ui()
	sync_view()

func finish_walk() -> void:
	if model.finished():
		return
	model.finish_walk()
	log_progress()
	count_walk()
	paused = false
	cancel_input()
	audio.suspend()
	audio.started = false
	update_ui()

func cancel_input() -> void:
	holding = false
	touch_index = -1

func toggle_pause() -> void:
	if model.finished():
		return
	paused = not paused
	cancel_input()
	if paused:
		audio.suspend()
	elif started:
		audio.begin()
	update_ui()

func toggle_pace() -> void:
	model.gentle = not model.gentle
	save_settings()
	update_ui()

func toggle_motion() -> void:
	reduced_motion = not reduced_motion
	wave_time = 0.0
	conversion_flash = 0.0
	save_settings()
	update_ui()

func toggle_sound() -> void:
	audio.set_enabled(not audio.enabled)
	if paused:
		audio.suspend()
	save_settings()
	update_ui()

func save_settings() -> void:
	store.gentle = model.gentle
	store.reduced_motion = reduced_motion
	store.sound = audio.enabled
	if persist:
		store.save_to_disk()

## Adds this walk's freed people to the all-walks total, once per walk.
func count_walk() -> void:
	if counted_walk or not model.finished():
		return
	counted_walk = true
	store.add_freed(model.freed)
	if persist:
		store.save_to_disk()

func begin_walk() -> void:
	if not started:
		started = true
		audio.begin()
		playtest.begin_session()
		playtest.record("session_started", run_seed, model.elapsed)

func log_progress() -> void:
	# Each milestone is logged once per walk (local only, opt-in).
	if not logged_conversion and model.conversions > 0:
		logged_conversion = true
		playtest.record("first_conversion", run_seed, model.elapsed)
	if not logged_release and model.releases > 0:
		logged_release = true
		playtest.record("first_release", run_seed, model.elapsed, {"freed": model.freed})
	if not logged_end and model.finished():
		logged_end = true
		playtest.record("run_ended", run_seed, model.elapsed, {
			"freed": model.freed, "freed_at_end": model.freed_at_end, "releases": model.releases, "overloads": model.overloads,
			"conversions": model.conversions, "peels": model.peels, "ended_early": model.ended_early,
			"npcs": model.positions.size(), "gentle": model.gentle, "reduced_effects": reduced_motion,
			"delivered": model.delivered, "sites_completed": model.sites_completed(), "peak_followers": model.peak_followers, "hazard_seconds": model.hazard_seconds,
		})

func release_group() -> void:
	if paused or model.finished() or not started:
		return
	var old_radius: float = model.radius()
	var count: int = model.release()
	if count == 0:
		return
	log_progress()
	wave_origin = model.player
	wave_extent = old_radius + minf(185.0, float(count) * 4.0)
	wave_time = 0.85
	audio.release_sound()
	haptic(RELEASE_HAPTIC_MS)
	notice = "The street opens up."
	if model.release_rule == Crowd.RULE_ROUTES:
		playtest.record("site_release", run_seed, model.elapsed, {"site": model.last_site, "count": count, "remaining": model.followers, "pressure": model.pressure})
	notice_time = 2.4
	update_ui()

## Short vibration on mobile. Off when effects are reduced.
func haptic(ms: int) -> void:
	if reduced_motion:
		return
	haptic_requests.append(ms)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		cancel_input()
		if started and not paused and not model.finished():
			toggle_pause()

func _input(event: InputEvent) -> void:
	# Release even when the pointer ends over a UI control.
	if event is InputEventScreenTouch and not event.pressed and event.index == touch_index:
		cancel_input()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and touch_index == -1:
		holding = false

func street_touch(pos: Vector2) -> bool:
	return pos.y >= 168.0 and pos.y < 1106.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_P:
				toggle_pause()
			KEY_R:
				restart()
			KEY_SPACE:
				release_group()
	if paused or model.finished():
		return
	if event is InputEventScreenTouch and event.pressed:
		if touch_index == -1 and street_touch(event.position):
			touch_index = event.index
			holding = true
			target = street.model_point(event.position)
			begin_walk()
	elif event is InputEventScreenDrag and event.index == touch_index:
		target = street.model_point(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if touch_index == -1 and street_touch(event.position):
			holding = true
			target = street.model_point(event.position)
			begin_walk()
	elif event is InputEventMouseMotion and holding and touch_index == -1:
		target = street.model_point(event.position)

func _physics_process(delta: float) -> void:
	if not paused and not model.finished():
		player_delta = Vector2.ZERO
		var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		direction += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		if holding:
			direction = (target - model.player).limit_length(35.0) / 35.0
		if not direction.is_zero_approx():
			begin_walk()
		if started:
			var old_conversions: int = model.conversions
			var old_overloads: int = model.overloads
			var old_player: Vector2 = model.player
			last_positions = model.positions.duplicate()
			model.step(delta, direction)
			player_delta = model.player - old_player
			visual_time += delta
			if model.conversions > old_conversions:
				conversion_flash = 0.32
				audio.conversion()
			if model.overloads > old_overloads:
				notice = "Too much attention. Try letting go."
				notice_time = 3.0
			audio.update_pressure(model.pressure, minf(1.0, float(model.freed) / 70.0))
			log_progress()
			if model.finished():
				count_walk()
				cancel_input()
				audio.suspend()
				audio.started = false
		wave_time = maxf(0.0, wave_time - delta)
		conversion_flash = maxf(0.0, conversion_flash - delta)
		notice_time = maxf(0.0, notice_time - delta)
	update_ui()
	sync_view()

func sync_view() -> void:
	street.sync(model, last_positions, player_delta, visual_time, reduced_motion, wave_origin, wave_extent, wave_time, conversion_flash)
	overlay.queue_redraw()

func update_ui() -> void:
	var ended: bool = model.finished()
	var seconds := maxi(0, ceili(Crowd.RUN_SECONDS - model.elapsed))
	hud.text = tr("%02ds   ·   With you: %d") % [seconds, model.followers]
	pause_button.text = "Resume" if paused else "Pause"
	pause_button.disabled = ended
	release_button.disabled = not started or paused or not model.can_release()
	release_button.text = "Making room…" if model.recovery > 0.0 and not ended else (tr("Let go  ·  %d") % model.followers if model.followers > 0 and not ended else "Let go")
	if model.release_rule == Crowd.RULE_AUTO and not ended:
		release_button.text = "People leave on their own" if model.followers > 0 else "Let go"
	elif model.release_rule == Crowd.RULE_ZONES and model.followers > 0 and model.recovery <= 0.0 and not ended and not model.in_zone():
		release_button.text = "Let go at a gathering place"
	if not started:
		prompt.text = "Hold the street to walk"
	elif ended:
		prompt.text = "The street goes on."
	elif paused:
		prompt.text = "Take your time."
	elif model.recovery > 0.0:
		prompt.text = "People are finding their own way"
	elif notice_time > 0.0:
		prompt.text = notice
	elif model.release_rule == Crowd.RULE_ZONES and model.followers > 0 and not model.in_zone():
		prompt.text = "Walk to a glowing gathering place"
	elif model.release_rule == Crowd.RULE_AUTO and model.followers > 0:
		prompt.text = "People drift off as attention builds"
	elif Crowd.attention_tier(model.pressure) >= 2:
		prompt.text = "Attention is high · Let go"
	elif model.followers > 0:
		prompt.text = "Grow the circle, or let go"
	else:
		prompt.text = "Keep walking"
	var show_modal := paused or ended
	modal_title.visible = show_modal
	modal_body.visible = show_modal
	restart_button.visible = show_modal
	finish_button.visible = paused and started
	pace_button.visible = paused
	motion_button.visible = paused
	sound_button.visible = paused
	if stats_switch != null:
		stats_switch.visible = paused
	restart_button.text = "Walk again" if ended else "Start over"
	if ended:
		modal_title.text = "The street goes on."
		modal_body.text = tr("%d people went their own way.\nNothing to collect. Nothing to lose.") % model.freed + "\n" + tr("Across all your walks: %d") % store.total_freed
	elif paused:
		modal_title.text = "A moment of your own"
		modal_body.text = "Resume or end your walk.\nYour time is yours."
	pace_button.text = "Pace: gentle" if model.gentle else "Pace: normal"
	motion_button.text = "Effects: reduced" if reduced_motion else "Effects: full"
	sound_button.text = "Sound: on" if audio.enabled else "Sound: off"
	if model.release_rule == Crowd.RULE_ROUTES:
		update_route_ui(ended)
	fit_all()

## Translations can be longer than English: shrink a control's font until its
## widest line fits, only when its text changes.
func fit_all() -> void:
	for control in fitted:
		var shown: String = control.atr(control.text)
		if fitted_text.get(control, null) == shown:
			continue
		fitted_text[control] = shown
		# Measure against the designed width: a long string widens the control
		# until the font shrinks, so its current size is not the room it has.
		var base: int = fitted[control].base
		var width: float = fitted[control].width
		var room: float = width - (40.0 if control is Button else 4.0)
		if control is CheckButton:
			room -= control.get_theme_icon("checked").get_width() + 4.0
		var font: Font = control.get_theme_font("font")
		var font_size := base
		while font_size > int(base * 0.6) and widest_line(font, shown, font_size) > room:
			font_size -= 1
		control.add_theme_font_size_override("font_size", font_size)
		control.size.x = width

func widest_line(font: Font, text: String, font_size: int) -> float:
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest

func update_route_ui(ended: bool) -> void:
	if ended:
		modal_body.text = tr("%d people went their own way.\nNothing to collect. Nothing to lose.") % model.freed + "\n%d / 4  ◆  %d" % [model.sites_completed(), model.delivered] + "\n" + tr("Across all your walks: %d") % store.total_freed
		return
	if paused:
		return
	var site: int = model.route_site()
	var count: int = model.route_release_count(site)
	if not started:
		prompt.text = "Hold the street to walk"
	elif model.recovery > 0.0:
		prompt.text = "People are finding their own way"
	elif model.hazard_gain_at(model.player) > 0.0 and model.followers > 0:
		prompt.text = "Walk to a glowing gathering place"
	elif site >= 0 and model.site_delivered[site] > 0:
		prompt.text = "Keep walking"
	elif site >= 0 and count == 0:
		prompt.text = "%d / %d" % [model.followers, Crowd.ROUTE_MIN[site]]
	elif count > 0:
		prompt.text = "Grow the circle, or let go"
	else:
		prompt.text = "Walk to a glowing gathering place"
	if count > 0:
		release_button.text = tr("Let go  ·  %d") % count
	elif model.recovery <= 0.0:
		release_button.text = "Let go at a gathering place"

func draw_overlay() -> void:
	# UI drawn after the dedicated 3D viewport and before interactive Controls.
	hatch_count = 0
	overlay.draw_rect(Rect2(0, 0, 720, 168), INK)
	overlay.draw_rect(Rect2(24, 145, 672, 10), Color("#415052"))
	var fill_end := 24.0 + 672.0 * model.pressure / 100.0
	overlay.draw_rect(Rect2(24, 145, 672.0 * model.pressure / 100.0, 10), SAGE.lerp(CORAL, model.pressure / 100.0))
	# Shape cue for the high tier, so the warning never relies on colour alone.
	if Crowd.attention_tier(model.pressure) >= 2:
		draw_attention_hatch(attention_notch_x(), fill_end)
	overlay.draw_rect(Rect2(attention_notch_x() - 1.5, 140, 3, 19), PAPER)
	var font := overlay.get_theme_font("font", "Label")  # project system font: covers every script
	overlay.draw_string(font, Vector2(26, 138), tr("Attention"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER)
	if model.release_rule == Crowd.RULE_ROUTES and not paused and not model.finished():
		draw_route_overlay(font)
	overlay.draw_rect(Rect2(0, 1106, 720, 174), INK)
	if paused or model.finished():
		overlay.draw_rect(Rect2(0, 168, 720, 938), Color(0.05, 0.09, 0.1, 0.85))
		overlay.draw_rect(Rect2(42, 386, 636, 716), Color("#293e40"))

## Centre x of the notch that marks where the high attention tier begins.
func attention_notch_x() -> float:
	return 24.0 + 672.0 * Crowd.HIGH_PRESSURE / 100.0

## 45-degree hatch lines inside the bar from `from_x` to `to_x`, y 145..155.
func draw_attention_hatch(from_x: float, to_x: float) -> void:
	var x := from_x
	while x < to_x:
		var run := minf(10.0, to_x - x)
		overlay.draw_line(Vector2(x, 155.0), Vector2(x + run, 155.0 - run), INK, 2.0)
		hatch_count += 1
		x += 12.0

func draw_route_overlay(font: Font) -> void:
	for i in Crowd.ROUTE_POINTS.size():
		var point: Vector2 = Crowd.ROUTE_POINTS[i]
		var done: bool = model.site_delivered[i] > 0
		var eligible: bool = model.route_release_count(i) > 0
		var tint := SAGE if done else PAPER if eligible else Color("#e7bf82")
		var box := Rect2(point + Vector2(-69, -30), Vector2(138, 48))
		overlay.draw_rect(box, tint)
		var title: String = ["CAFÉ", "PARK", "MARKET", "SQUARE"][i]
		var caption: String = "%s  %d–%d" % [title, Crowd.ROUTE_MIN[i], Crowd.ROUTE_CAP[i]]
		if done:
			caption = "%s  ✓%d" % [title, model.site_delivered[i]]
		overlay.draw_string(font, box.position + Vector2(5, 28), caption, HORIZONTAL_ALIGNMENT_CENTER, 128, 16, INK)
	for i in model.route_hazards.size():
		var center: Vector2 = model.route_hazards[i]
		overlay.draw_arc(center, Crowd.HAZARD_RADIUS[i], 0.0, TAU, 48, Color(1, 0.35, 0.45, 0.7), 2.5, true)
		overlay.draw_string(font, center + Vector2(-35, 5), ["LIVE", "DRONE", "ADS"][i], HORIZONTAL_ALIGNMENT_CENTER, 70, 18, CORAL)
