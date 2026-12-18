extends RefCounted
## Minesweeper Table languages: the string table lives in i18n/strings.csv (built from
## i18n/ui/*.json by tools/i18n_build.py). The player's choice is saved with the game; ""
## follows the device language. Fonts: Figtree and Literata cover Latin; every other
## script gets an explicit fallback, because Godot's automatic system fallback draws nothing
## on iOS. Approach adapted from games/hearts-table/scripts/i18n.gd.

## [Godot locale, name of the language in that language]. English first, then by code.
const LANGS := [
	["en", "English"], ["af", "Afrikaans"], ["am", "አማርኛ"], ["ar", "العربية"],
	["az", "Azərbaycan"], ["be", "Беларуская"], ["bg", "Български"], ["bn", "বাংলা"],
	["ca", "Català"], ["cs", "Čeština"], ["da", "Dansk"], ["de", "Deutsch"],
	["el", "Ελληνικά"], ["es", "Español (España)"], ["es_MX", "Español (Latinoamérica)"],
	["et", "Eesti"], ["eu", "Euskara"], ["fa", "فارسی"], ["fi", "Suomi"], ["fil", "Filipino"],
	["fr", "Français"], ["fr_CA", "Français (Canada)"], ["gl", "Galego"], ["gu", "ગુજરાતી"],
	["he", "עברית"], ["hi", "हिन्दी"], ["hr", "Hrvatski"], ["hu", "Magyar"], ["hy", "Հայերեն"],
	["id", "Bahasa Indonesia"], ["is", "Íslenska"], ["it", "Italiano"], ["ja", "日本語"],
	["ka", "ქართული"], ["kk", "Қазақ тілі"], ["km", "ខ្មែរ"], ["kn", "ಕನ್ನಡ"], ["ko", "한국어"],
	["ky", "Кыргызча"], ["lo", "ລາວ"], ["lt", "Lietuvių"], ["lv", "Latviešu"],
	["mk", "Македонски"], ["ml", "മലയാളം"], ["mn", "Монгол"], ["mr", "मराठी"],
	["ms", "Bahasa Melayu"], ["my", "မြန်မာ"], ["nb", "Norsk"], ["ne", "नेपाली"],
	["nl", "Nederlands"], ["or", "ଓଡ଼ିଆ"], ["pa", "ਪੰਜਾਬੀ"], ["pl", "Polski"],
	["pt", "Português (Portugal)"], ["pt_BR", "Português (Brasil)"], ["rm", "Rumantsch"],
	["ro", "Română"], ["ru", "Русский"], ["si", "සිංහල"], ["sk", "Slovenčina"],
	["sl", "Slovenščina"], ["sq", "Shqip"], ["sr", "Српски"], ["sv", "Svenska"],
	["sw", "Kiswahili"], ["ta", "தமிழ்"], ["te", "తెలుగు"], ["th", "ไทย"], ["tr", "Türkçe"],
	["uk", "Українська"], ["ur", "اردو"], ["vi", "Tiếng Việt"], ["zh_Hans", "简体中文"],
	["zh_Hant", "繁體中文"], ["zu", "isiZulu"],
]

## Han characters need an explicit family; Japanese, Chinese and Korean draw them
## differently, so the player's language picks the first family. PingFang is left out:
## Godot cannot read it on macOS or iOS.
const CJK_FAMILIES := {
	"ja": ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP", "Noto Sans JP"],
	"ko": ["Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR"],
	"zh_Hant": ["Heiti TC", "Hiragino Sans GB", "STHeiti", "Noto Sans CJK TC", "Noto Sans TC", "Droid Sans Fallback"],
	"zh": ["Heiti SC", "Hiragino Sans GB", "STHeiti", "Noto Sans CJK SC", "Noto Sans SC", "Droid Sans Fallback"],
}
## iOS gives Godot no readable Chinese font: the game bundles Noto Sans SC/TC (SIL OFL,
## fonts/OFL-NotoSansCJK.txt), cut to the characters its Chinese text uses by
## tools/make_cjk_fonts.py. The files exist once a Chinese table is shipped; until then
## attach_fallbacks() skips them.
const BUNDLED_CJK := {
	"zh": "res://fonts/NotoSansSC-Mine.ttf",
	"zh_Hant": "res://fonts/NotoSansTC-Mine.ttf",
}

const LATIN_EXT := "res://fonts/Lato-Mine-Bold.ttf"

static var _device_fonts: Array[Font] = []
static var _device_for := ""


static func t(text: String) -> String:
	return String(TranslationServer.translate(text))


## Sets the game's language: a locale from LANGS, or "" for the device language.
static func apply(lang: String) -> void:
	TranslationServer.set_locale(lang if is_known(lang) else device_locale())


static func is_known(lang: String) -> bool:
	return LANGS.any(func(p: Array) -> bool: return p[0] == lang)


## The languages the picker offers: the English master plus every language whose table is
## shipped (loaded from project.godot's locale/translations). The 76-entry roster does not
## offer a language that has no text yet.
static func offered() -> Array:
	var loaded := TranslationServer.get_loaded_locales()
	return LANGS.filter(func(p: Array) -> bool: return p[0] == "en" or p[0] in loaded)


## The shipped locale closest to the device's: script first for Chinese, then region,
## then language; English when nothing matches.
## Tests set this to "en" so that English assertions hold on any machine language.
static var forced_device := ""


static func device_locale() -> String:
	return best_match(forced_device if forced_device != "" else OS.get_locale())


static func best_match(os_locale: String) -> String:
	var loc := os_locale.replace("-", "_")
	var parts := loc.split("_")
	var lang := parts[0].to_lower()
	if lang == "zh":
		var hant := loc.contains("Hant") or loc.ends_with("_TW") or loc.ends_with("_HK") or loc.ends_with("_MO")
		return "zh_Hant" if hant else "zh_Hans"
	if lang == "no" or lang == "nn":
		return "nb"
	if lang == "tl":
		return "fil"
	if lang == "iw":
		return "he"
	if lang == "in":
		return "id"
	if lang == "es":
		return "es" if loc == "es" or loc.ends_with("_ES") else "es_MX"
	if lang == "pt":
		return "pt" if loc.ends_with("_PT") else "pt_BR"
	if lang == "fr":
		return "fr_CA" if loc.ends_with("_CA") else "fr"
	return lang if is_known(lang) else "en"


static func name_of(lang: String) -> String:
	for p in LANGS:
		if p[0] == lang:
			return p[1]
	return ""


static func cjk_key(locale: String) -> String:
	if locale.begins_with("ja"):
		return "ja"
	if locale.begins_with("ko"):
		return "ko"
	if locale.begins_with("zh_Hant") or locale in ["zh_TW", "zh_HK", "zh_MO"]:
		return "zh_Hant"
	return "zh"


## Gives `fonts` fallbacks that draw the current language (and, for the language picker,
## every language's own name). Returns false when the current language still cannot be drawn:
## the caller then shows English rather than blank text.
static func attach_fallbacks(fonts: Array, with_names: bool = false) -> bool:
	var locale := TranslationServer.get_locale()
	var key := cjk_key(locale)
	# The bundled Chinese fonts lead only in Chinese; elsewhere they come last, so Japanese
	# kanji keep Japanese letterforms from the device.
	var order: Array = [key] if BUNDLED_CJK.has(key) else []
	for other in BUNDLED_CJK:
		if other != key:
			order.append(other)
	var bundled: Array[Font] = []
	for k in order:
		if ResourceLoader.exists(BUNDLED_CJK[k]):
			bundled.append(load(BUNDLED_CJK[k]))
	var chinese := locale.begins_with("zh")
	var chain: Array[Font] = []
	# Figtree and Literata draw Latin. Cyrillic, Greek and Vietnamese come from a bundled
	# Lato Bold subset (SIL OFL, fonts/OFL-Lato.txt): the device fallback for them drew
	# with wide gaps between letters on macOS, and iOS gives no automatic fallback at all.
	if ResourceLoader.exists(LATIN_EXT):
		chain.append(load(LATIN_EXT))
	if chinese:
		chain.append_array(bundled)
	var names: Array = CJK_FAMILIES[key].duplicate()
	for other in CJK_FAMILIES:
		if other != key:
			names.append_array(CJK_FAMILIES[other])
	var cjk := SystemFont.new()
	cjk.font_names = PackedStringArray(names)
	chain.append(cjk)
	var sample := translated_sample() + (names_sample() if with_names else "")
	# has_char() also searches a font's fallbacks, so look for missing letters with a bare
	# copy: the old chain would hide them. (Clearing the live fonts instead makes text
	# reshape mid-frame and leaves buttons stretched.)
	var base: Font = (fonts[0] as Font).duplicate()
	base.fallbacks = []
	var cache_key := locale + ("+names" if with_names else "")
	if _device_for != cache_key:
		_device_fonts = device_fonts_for(base, chain, sample)
		_device_for = cache_key
	chain.append_array(_device_fonts)
	if not chinese:
		chain.append_array(bundled)
	# Every font in the chain lifts the line height (Font.get_height() takes the tallest), and
	# the CJK families are tall: on the 8 x 10 board at 375 x 667 that cost the squares their
	# 44 px. When Figtree, Literata and Lato already draw every letter of the current text,
	# keep only Lato. The language list (with_names) always gets the full chain.
	if not with_names and not chinese and _covered(base, chain[0] if not chain.is_empty() else null, sample):
		chain = chain.slice(0, 1) if ResourceLoader.exists(LATIN_EXT) else []
	for f in fonts:
		(f as Font).fallbacks = chain
	return locale.begins_with("en") or renders(fonts[0], translated_sample())


## True when `base` (or `latin`, the bundled Latin/Cyrillic/Greek subset) has every letter of `text`.
static func _covered(base: Font, latin: Font, text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or base.has_char(c) or (latin != null and latin.has_char(c)):
			continue
		return false
	return true


## Godot's automatic system-font fallback draws nothing on iOS, so load the device fonts
## that cover the text and attach them explicitly. Collections (.ttc) hold several faces;
## keep the face with the letter.
static func device_fonts_for(base: Font, known: Array[Font], text: String) -> Array[Font]:
	var found: Array[Font] = []
	var tried := {}
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or base.has_char(c) or known.any(func(f: Font) -> bool: return f.has_char(c)) \
				or found.any(func(f: Font) -> bool: return f.has_char(c)):
			continue
		for path in OS.get_system_font_path_for_text("sans-serif", String.chr(c)):
			if path.get_file().begins_with("LastResort") or tried.has(path):
				continue  # LastResort draws placeholder boxes, not letters
			tried[path] = true
			var probe := FontFile.new()
			if probe.load_dynamic_font(path) != OK:
				continue
			# Some collections start with a Black or Thin face: keep the one nearest regular.
			# The face index must be set before the data, or every face reads as face 0.
			var bytes := FileAccess.get_file_as_bytes(path)
			var best: FontFile = null
			for face in probe.get_face_count():
				var font := FontFile.new()
				font.set_face_index(0, face)
				font.data = bytes
				if font.has_char(c) and (best == null or _off_regular(font) < _off_regular(best)):
					best = font
			if best != null:
				found.append(best)
				break
	return found


static func _off_regular(font: FontFile) -> int:
	return absi(font.font_weight - 400) + absi(font.font_stretch - 100)


## True when the font or one of its fallbacks draws every letter of `text`, with real
## width (some iOS fonts claim Sinhala letters but draw them with none).
static func renders(font: Font, text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or font.has_char(c):
			continue
		if not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(c)):
			return false
	var visible := text.replace(" ", "").replace("\n", "").length()
	return visible == 0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x / visible > 6.0


## Every translated string of the current language.
static func translated_sample() -> String:
	var table := TranslationServer.get_translation_object(TranslationServer.get_locale())
	return "" if table == null else "".join(table.get_translated_message_list())


static func names_sample() -> String:
	return "".join(LANGS.map(func(p: Array) -> String: return p[1]))
