extends "res://scripts/sheet.gd"
## Settings: sound, vibration, reading aids, motion, the hit chance, the language, the usage
## statistics switch (the kit's, with its Privacy policy button) and the Terms of Service.

const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const TERMS_URL := "https://runlumi.app/games/terms/"


func fill() -> void:
	heading.text = I18n.k("Settings")
	var s: Dictionary = app.data["settings"]
	for entry: Array in [["sound", I18n.k("Sound"), "SoundSwitch"], ["haptics", I18n.k("Vibration"), "VibrationSwitch"],
			["larger_text", I18n.k("Larger text"), "LargeTextSwitch"], ["high_contrast", I18n.k("High contrast"), "HighContrastSwitch"],
			["reduce_motion", I18n.k("Reduce motion"), "ReduceMotionSwitch"], ["hit_chance", I18n.k("Show hit chance"), "HitChanceSwitch"]]:
		var key: String = entry[0]
		var sw := Ui.switch(body, entry[1], bool(s.get(key, false)))
		sw.name = entry[2]
		sw.toggled.connect(func(on: bool) -> void: app.set_setting(key, on))
	var language := Ui.button(body, I18n.k("Language"), "plain")
	language.name = "LanguageButton"
	language.pressed.connect(func() -> void: app.open_sheet("language"))
	var share: BaseButton = Telemetry.switch_in(body)
	if share != null:
		_dress_share(share)
	# The kit's own policy button, placed and dressed like the buttons around it.
	var privacy: Button = Telemetry.privacy_link_in(body)
	if privacy != null:
		Ui.dress(privacy, "plain")
	var terms := Ui.button(body, I18n.k("Terms of Service"), "plain")
	terms.name = "TermsButton"
	terms.pressed.connect(func() -> void: app.open_url.call(TERMS_URL))


## The kit's switch, dressed like the ones above it.
func _dress_share(share: BaseButton) -> void:
	var like := Ui.switch(body, "", share.button_pressed)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		share.add_theme_stylebox_override(state, like.get_theme_stylebox(state))
	for icon in ["checked", "unchecked", "checked_mirrored", "unchecked_mirrored"]:
		(share as CheckButton).add_theme_icon_override(icon, like.get_theme_icon(icon))
	for colour in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		share.add_theme_color_override(colour, like.get_theme_color("font_color"))
	share.add_theme_font_override("font", P.text_font())
	share.add_theme_font_size_override("font_size", 18)
	body.remove_child(like)
	like.queue_free()
