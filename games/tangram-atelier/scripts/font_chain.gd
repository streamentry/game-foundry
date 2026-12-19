extends RefCounted
## Font fallbacks for the current language. The bundled Manrope (UI) and Source Serif 4 (titles and
## numbers) draw Latin, Latin Extended (Vietnamese), Cyrillic and Greek on their own (tests/test_font_cover.gd),
## so only the scripts they lack use a fallback: CJK, Arabic, Hebrew, Persian, Urdu, Devanagari, Bengali and
## Thai take the system families from i18n.gd, ordered for the current language.

const I18n = preload("res://scripts/i18n.gd")


static func apply(f_title: Font, f_num: Font, f_ui: Font, f_ui_bold: Font) -> void:
	var loc := TranslationServer.get_locale()
	for pair in [[f_title, 600], [f_num, 500], [f_ui, 500], [f_ui_bold, 600], [ThemeDB.fallback_font, 400]]:
		if pair[0] is Font:
			(pair[0] as Font).fallbacks = I18n.fallbacks(loc, pair[1])
