extends RefCounted
## In-game languages: the supported list, each language's own name, applying a choice and
## looking up a translated string. English is the source: every player-visible string is
## its own key (i18n/src/en.json; i18n/strings.csv is built by tools/build_strings.py).

## Supported locale codes in roster order. The picker lists a language once its translation
## is loaded (available()), so a code here is not yet a promise of a translation.
const LANGS := ["en", "ar", "bg", "bn", "ca", "cs", "da", "de", "el", "es", "fa", "fi", "fil", "fr", "he", "hi", "hr", "hu", "id", "it", "ja", "ko", "ms", "nb", "nl", "pl", "pt_BR", "pt_PT", "ro", "ru", "sk", "sv", "th", "tr", "uk", "ur", "vi", "zh_CN", "zh_TW"]

## Each language named in its own script (never translated).
const NAMES := {
	"en": "English", "ar": "العربية", "bg": "Български", "bn": "বাংলা", "ca": "Català",
	"cs": "Čeština", "da": "Dansk", "de": "Deutsch", "el": "Ελληνικά", "es": "Español",
	"fa": "فارسی", "fi": "Suomi", "fil": "Filipino", "fr": "Français", "he": "עברית",
	"hi": "हिन्दी", "hr": "Hrvatski", "hu": "Magyar", "id": "Bahasa Indonesia", "it": "Italiano",
	"ja": "日本語", "ko": "한국어", "ms": "Bahasa Melayu", "nb": "Norsk bokmål", "nl": "Nederlands",
	"pl": "Polski", "pt_BR": "Português (Brasil)", "pt_PT": "Português (Portugal)", "ro": "Română",
	"ru": "Русский", "sk": "Slovenčina", "sv": "Svenska", "th": "ไทย", "tr": "Türkçe",
	"uk": "Українська", "ur": "اردو", "vi": "Tiếng Việt", "zh_CN": "中文(简体)", "zh_TW": "中文(繁體)",
}


## Translates a source string. A key with no translation, or an empty cell, reads as English.
static func t(key: String) -> String:
	return str(TranslationServer.translate(key))


## Applies a saved choice; "" follows the phone's language (Godot picks the closest match).
static func apply(code: String) -> void:
	TranslationServer.set_locale(OS.get_locale() if code == "" else code)


## The languages the picker offers: those with a loaded translation, English always.
static func available() -> Array:
	var loaded := TranslationServer.get_loaded_locales()
	var out: Array = []
	for code in LANGS:
		if code == "en" or loaded.has(code):
			out.append(code)
	return out


## The name shown for a choice: "Phone setting" for "", otherwise the language in itself.
static func name_of(code: String) -> String:
	if code == "":
		return t("Phone setting")
	return str(NAMES.get(code, code))


## System families for Chinese, Japanese and Korean, per platform (Apple names first, then
## the Noto families Android and desktop Linux ship). The bundled Latin fonts have no CJK
## glyphs, and the engine's automatic fallback can settle on a kana-only face that has no
## kanji, so each script gets its own explicit fallback.
const CJK := {
	"ja": ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP", "Noto Sans JP"],
	"zh_CN": ["Heiti SC", "PingFang SC", "Noto Sans CJK SC", "Noto Sans SC"],
	"zh_TW": ["Heiti TC", "PingFang TC", "Noto Sans CJK TC", "Noto Sans TC"],
	"ko": ["Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR"],
}


## Fallback fonts for the current language: its own CJK family first (so shared Han
## characters take that language's forms), then the others, so the language picker's own
## names always render.
static func fallbacks(locale: String, weight: int) -> Array[Font]:
	var order: Array = []
	for code in CJK:
		if locale.begins_with(code) or (code == "zh_CN" and locale in ["zh", "zh_SG", "zh_Hans"]) or (code == "zh_TW" and locale in ["zh_HK", "zh_MO", "zh_Hant"]):
			order.append(code)
	for code in CJK:
		if not order.has(code):
			order.append(code)
	var out: Array[Font] = []
	if DisplayServer.get_name() == "headless":
		return out  # no system fonts to look up; tests measure with the bundled fonts
	for code in order:
		var names := PackedStringArray()
		for n in CJK[code]:
			if OS.get_system_font_path(n, weight) != "":
				names.append(n)
		if names.is_empty():
			continue  # not on this device: the engine's own system fallback still applies
		var f := SystemFont.new()
		f.font_names = names
		f.font_weight = weight
		out.append(f)
	return out
