extends RefCounted
## Font fallbacks for the current language. Fraunces (titles, numbers) has Latin only and
## Nunito (UI) has no Greek. Bundled fonts come before the system ones: Nunito for Cyrillic
## and Vietnamese titles, then a Greek subset of Lato (SIL OFL, fonts/OFL-Lato.txt), so no
## letter falls to a device font with broken spacing. CJK and other scripts use the system
## families from i18n.gd.

const I18n = preload("res://scripts/i18n.gd")
const GREEK_REGULAR := "res://fonts/Lato-Greek-Regular.ttf"
const GREEK_BOLD := "res://fonts/Lato-Greek-Bold.ttf"


static func apply(f_title: Font, f_num: Font, f_ui: Font, f_ui_bold: Font) -> void:
	var loc := TranslationServer.get_locale()
	for pair in [[f_title, 700], [f_num, 700], [f_ui, 400], [f_ui_bold, 700], [ThemeDB.fallback_font, 400]]:
		if pair[0] is Font:
			(pair[0] as Font).fallbacks = I18n.fallbacks(loc, pair[1])
	var greek := load(GREEK_REGULAR) as Font
	var greek_bold := load(GREEK_BOLD) as Font
	_prepend(f_ui, [greek])
	_prepend(f_ui_bold, [greek_bold])
	_prepend(f_title, [f_ui_bold, greek_bold])
	_prepend(f_num, [f_ui_bold, greek_bold])


static func _prepend(f: Font, first: Array) -> void:
	if f == null:
		return
	var chain: Array[Font] = []
	for g in first:
		if g is Font:
			chain.append(g)
	chain.append_array(f.fallbacks)
	f.fallbacks = chain
