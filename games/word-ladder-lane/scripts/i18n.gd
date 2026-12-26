extends RefCounted
## The game's languages. The table is i18n/strings.csv. The choice is kept in user://settings.json;
## "" follows the device. Letters the bundled fonts lack
## come from explicit fallbacks, because Godot's automatic fallback draws nothing on iOS, and
## Chinese comes from bundled Noto Sans subsets. The puzzle words are English in every language.
## Adapted from games/number-pyramid/scripts/i18n.gd.

## Body, bold and title families; the title falls back to the bold body face first.
const BODY := preload("res://theme/body.tres")
const SANS_BOLD := preload("res://theme/bold.tres")
## Greek, which the two families above lack: Manrope (SIL OFL).
const WIDE := preload("res://theme/wide.tres")
const WIDE_BOLD := preload("res://theme/wide_bold.tres")
const TITLE_FILE := preload("res://fonts/IBMPlexSerif-Bold.ttf")

## [Godot locale, name of the language in that language]. English first, then by code.
const LANGS := [
	["en", "English"], ["ar", "العربية"], ["bg", "Български"], ["ca", "Català"],
	["cs", "Čeština"], ["da", "Dansk"], ["de", "Deutsch"], ["el", "Ελληνικά"],
	["es", "Español (España)"], ["es_MX", "Español (Latinoamérica)"], ["fi", "Suomi"],
	["fr", "Français"], ["fr_CA", "Français (Canada)"], ["he", "עברית"],
	["hi", "हिन्दी"], ["hr", "Hrvatski"], ["hu", "Magyar"], ["id", "Bahasa Indonesia"],
	["it", "Italiano"], ["ja", "日本語"], ["ko", "한국어"], ["ms", "Bahasa Melayu"],
	["nb", "Norsk"], ["nl", "Nederlands"], ["pl", "Polski"], ["pt", "Português (Portugal)"],
	["pt_BR", "Português (Brasil)"], ["ro", "Română"], ["ru", "Русский"], ["sk", "Slovenčina"],
	["sv", "Svenska"], ["th", "ไทย"], ["tr", "Türkçe"], ["uk", "Українська"], ["vi", "Tiếng Việt"],
	["zh_Hans", "简体中文"], ["zh_Hant", "繁體中文"],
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
	"zh": "res://fonts/NotoSansSC-Ladder.ttf",
	"zh_Hant": "res://fonts/NotoSansTC-Ladder.ttf",
}

## Set by the pseudo-locale test: used instead of any other language.
static var test_locale := ""
static var _device_fonts: Array[Font] = []
static var _device_for := ""


static func t(text: String) -> String:
	return String(TranslationServer.translate(text))


## Sets the game's language: a locale from LANGS, or "" for the device language.
static func apply(lang: String) -> void:
	TranslationServer.set_locale(test_locale if test_locale != "" else (lang if is_known(lang) else device_locale()))


static func is_known(lang: String) -> bool:
	return LANGS.any(func(p: Array) -> bool: return p[0] == lang)


## Languages the picker offers: those whose table is shipped.
static func offered() -> Array:
	var loaded := TranslationServer.get_loaded_locales()
	return LANGS.filter(func(p: Array) -> bool: return p[0] == "en" or p[0] in loaded)


## The shipped locale closest to the device's: script first for Chinese, then region,
## then language; English when nothing matches.
static func device_locale() -> String:
	return best_match(OS.get_locale())


static func best_match(os_locale: String) -> String:
	var loc := os_locale.replace("-", "_")
	var parts := loc.split("_")
	var lang := parts[0].to_lower()
	if lang == "zh":
		var hant := loc.contains("Hant") or not loc.contains("Hans") and (loc.ends_with("_TW") or loc.ends_with("_HK") or loc.ends_with("_MO"))
		return "zh_Hant" if hant else "zh_Hans"
	if lang == "no" or lang == "nn":
		return "nb"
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
## every language's own name). `fonts` is [body, bold, title]; the title gets the body
## family first. Returns false when the current language still cannot be drawn:
## the caller then shows English rather than blank text.
static func attach_fallbacks(fonts: Array, with_names: bool = false) -> bool:
	var locale := TranslationServer.get_locale()
	var chain := _chain(locale, fonts[0], with_names)
	for f in fonts:
		var font := f as Font
		var all: Array[Font] = []
		if font == TITLE_FILE:
			all.append(SANS_BOLD)
		all.append(WIDE_BOLD if font == TITLE_FILE or font == SANS_BOLD else WIDE)
		all.append_array(chain)
		font.fallbacks = all
	return locale.begins_with("en") or renders(fonts[0], translated_sample())


## The fallback chain shared by every game font: bundled Chinese, device Han, then the device
## fonts for letters the bundled fonts lack.
static func _chain(locale: String, base_font: Font, with_names: bool) -> Array[Font]:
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
	if chinese:
		chain.append_array(bundled)
	var names: Array = CJK_FAMILIES[key].duplicate()
	for other in CJK_FAMILIES:
		if other != key:
			names.append_array(CJK_FAMILIES[other])
	var cjk := device_family(names, base_font)
	if cjk != null:
		chain.append(cjk)
	var sample := translated_sample() + (names_sample() if with_names else "")
	# has_char() also searches a font's fallbacks, so look for missing letters with a bare
	# copy: the old chain would hide them. (Clearing the live fonts instead makes text
	# reshape mid-frame and leaves buttons stretched.)
	var base: Font = base_font.duplicate()
	base.fallbacks = []
	var cache_key := locale + ("+names" if with_names else "")
	if _device_for != cache_key:
		var known: Array[Font] = chain.duplicate()
		known.append(WIDE)
		_device_fonts = device_fonts_for(base, known, sample)
		_device_for = cache_key
	chain.append_array(_device_fonts)
	if not chinese:
		chain.append_array(bundled)
	return chain


## The device's first font among `names`, or null when it has none of them. Godot then quietly
## answers with the project's own font, and a font that is its own fallback crashes the game.
static func device_family(names: Array, own: Font) -> Font:
	var family := SystemFont.new()
	family.font_names = PackedStringArray(names)
	return null if family.get_rids()[0] == own.get_rids()[0] else family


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
	var text := "" if table == null else "".join(table.get_translated_message_list())
	# Signs set in code (the route after a win, the language list) are not in the table but need a face too.
	return text + SIGNS


const SIGNS := "→•…·"


static func names_sample() -> String:
	return "".join(LANGS.map(func(p: Array) -> String: return p[1]))

