extends Control
## Root of The Second Arrow. Owns the saved progress and routes between screens.
## The first screen is the play screen; How to play opens as an overlay on the
## first Start press. apply_text_scale() is the hook the layout audit uses.

const Palette = preload("res://scripts/palette.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/second_arrow_rules.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const StagesPage = preload("res://scripts/stages_page.gd")
const SettingsPage = preload("res://scripts/settings_page.gd")
const PlayPage = preload("res://scripts/play_page.gd")

var progress: Dictionary = {}
var text_scale: float = 1.0
var _content: Control
var _pages: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Palette.make_theme()
	var backdrop := ColorRect.new()
	backdrop.color = Palette.BACKGROUND
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	SafeArea.attach(_content)
	progress = Progress.load_saved()
	_pages = {
		"play": PlayPage.new(),
		"stages": StagesPage.new(),
		"settings": SettingsPage.new(),
	}
	for key in _pages:
		var page: Control = _pages[key]
		_content.add_child(page)
		page.setup(self)
		page.visible = false
	apply_text_scale(Progress.text_scale(progress))
	var resume: Variant = progress.get("resume")
	var first: int = int(resume["stage"]) if resume != null else 1
	open_stage(first)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST,
			NOTIFICATION_WM_GO_BACK_REQUEST]:
		var play: PlayPage = _pages.get("play")
		if play != null and is_inside_tree():
			play.pause_and_store()


## Text size for every screen (1.0, 1.25 or 1.5). Fonts come from the theme, so
## every label and button follows at once.
func apply_text_scale(scale_value: float) -> void:
	text_scale = clampf(scale_value, 1.0, 1.5)
	Palette.apply_scale(theme, text_scale)
	for key in _pages:
		(_pages[key] as Control).on_text_scale(text_scale)


## Screenshot hook (tests/capture_screens.gd): the first screen with overlays
## dismissed and a few seconds of real play, so the board shows game objects.
func capture_play_state() -> void:
	open_stage(1)
	(_pages["play"] as PlayPage).capture_advance()


func page(page_name: String) -> Control:
	return _pages.get(page_name)


## The layer above every screen; the play page's overlays live here.
func overlay_host() -> Control:
	return _content


func open(page_name: String) -> void:
	if not _pages.has(page_name):
		return
	if page_name != "play" and _pages["play"].visible:
		(_pages["play"] as PlayPage).pause_and_store()
	for key in _pages:
		(_pages[key] as Control).visible = key == page_name
	(_pages[page_name] as Control).show_page()


func open_stage(index: int) -> void:
	var play: PlayPage = _pages["play"]
	play.start(index, current_pace())
	open("play")


func current_pace() -> String:
	return str(progress["pace"])


func pace_name() -> String:
	return "Slow" if current_pace() == Progress.PACE_SLOW else "Normal"


func set_progress(updated: Dictionary) -> void:
	progress = Progress.validated(updated)
	Progress.save(progress)


func mark_intro_seen() -> void:
	set_progress(Progress.with_intro_seen(progress))


## Saves a run that can continue. An empty run clears the saved one.
func store_run(chosen_pace: String, stage: int, run: Dictionary) -> void:
	if run.is_empty():
		set_progress(Progress.without_run(progress))
	else:
		set_progress(Progress.with_run(progress, chosen_pace, stage, Rules.for_save(run)))


## Records a finished run and clears the saved run.
func finish_run(chosen_pace: String, stage: int, won: bool) -> void:
	set_progress(Progress.with_result(progress, chosen_pace, stage, won))
