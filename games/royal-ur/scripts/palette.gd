extends RefCounted
## Colour tokens and type of Royal Game of Ur: Open Dice (DESIGN.md, Palette and Type).
## Lapis, shell and carnelian on a dark table. tests/test_contrast.gd measures the pairs.

const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const TABLE := Color("#10121C")        # the dark table behind everything
const SHEET := Color("#181B29")        # a sheet laid on the table
const PANEL := Color("#222739")        # the dice tray and cards on a sheet
const PANEL_EDGE := Color("#474E6E")
const BED := Color("#07080E")          # bitumen bed the squares sit in
const LAPIS := Color("#1D3A7A")        # a square
const LAPIS_DEEP := Color("#122657")
const LAPIS_BRIGHT := Color("#2A4E9C") # a chosen switch or button
const SHELL := Color("#F2EAD7")        # inlay lines and main text
const SHELL_SOFT := Color("#C8BEA6")   # second-rank text
const CARNELIAN := Color("#B4422A")    # red centres
const CARNELIAN_SOFT := Color("#F3A08A") # a warning on the dark table
const GOLD := Color("#E8C267")         # pyrite flecks, "can move" and focus
const IVORY := Color("#EFE4C8")        # the ivory piece and the main button
const IVORY_EDGE := Color("#A8946A")
const STONE := Color("#312C2E")        # the dark-stone piece
const STONE_EDGE := Color("#A89A8C")   # the dark piece's rim, 3:1 against lapis
const INK := Color("#1C1812")          # writing on ivory

const DISPLAY_PATH := "res://fonts/Piazzolla-Variable.ttf"
const TEXT_PATH := "res://fonts/SourceSans3-Variable.ttf"

static var _fonts := {}


static func _font(key: String, path: String, weight: int, axes: Dictionary, features: Dictionary) -> Font:
	if not _fonts.has(key):
		_fonts[key] = Look.font(path, weight, axes, features)
	return _fonts[key]


## Piazzolla, for titles.
static func title_font() -> Font:
	return _font("title", DISPLAY_PATH, 700, {"opsz": 24}, {})


## Piazzolla with lining, even-width figures, for the dice total and counts.
static func number_font() -> Font:
	return _font("number", DISPLAY_PATH, 700, {"opsz": 30}, {"lnum": 1, "tnum": 1})


## Source Sans 3, for everything read.
static func text_font() -> Font:
	return _font("text", TEXT_PATH, 450, {}, {"lnum": 1})


static func bold_font() -> Font:
	return _font("bold", TEXT_PATH, 680, {}, {"lnum": 1})


## Gives every font fallbacks for the current language, and with `with_names` for the names of
## all languages too (the language list; it costs time, so the start does without). False when a
## letter of the language cannot be drawn on this device: the caller then shows English.
static func relink_fonts(with_names: bool = false) -> bool:
	var read := I18n.attach_fallbacks([text_font(), bold_font()], with_names)
	# A letter the title face lacks comes from the reading face before any other.
	var titles := I18n.attach_fallbacks([title_font(), number_font()], with_names, [text_font()])
	return read and titles


## Drops the cached fonts (tests that change language use a fresh chain).
static func forget_fonts() -> void:
	_fonts.clear()
