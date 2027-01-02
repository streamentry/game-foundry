extends "res://scripts/sheet.gd"
## The languages this build carries, each named in its own writing, and "Device language".
## A language appears here as soon as its column is in the string table.


## The locales of I18n.LANGS that have a loaded table.
static func offered() -> Array:
	var loaded := TranslationServer.get_loaded_locales()
	return I18n.LANGS.filter(func(p: Array) -> bool: return p[0] in loaded)


func fill() -> void:
	# Each language is named in its own letters.
	P.relink_fonts(true)
	heading.text = I18n.k("Language")
	var now := str(app.data["settings"].get("language", ""))
	var group := ButtonGroup.new()
	var entries: Array = [["", I18n.k("Device language")]]
	entries.append_array(offered())
	for entry: Array in entries:
		var code: String = entry[0]
		var b := Ui.choice(body, entry[1], now == code)
		b.name = "Lang_%s" % (code if code != "" else "device")
		b.button_group = group
		if code != "":
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.pressed.connect(func() -> void: app.set_language(code))
