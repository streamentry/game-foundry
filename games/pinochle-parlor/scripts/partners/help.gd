extends RefCounted
## The "?" sheet for both games: the rules in three illustrated steps, what melds and cards are
## worth, a key to every mark on the table, and "Why?" for the last hint.

const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/partners/auction.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Marks = preload("res://scripts/partners/marks.gd")
const Meter = preload("res://scripts/partners/meter.gd")

const NO_HINT := "Ask for a hint first, then look here."
const IVORY := Color("#F1E9D6")
const MUTED := Color("#CFC6B0")
const BRASS := Color("#D3AE63")
const INK := Color("#1A1A24")
const NAVY_DEEP := Color("#0F1528")
const MINI := Vector2(38, 54)
## Card ids: suit * 12 + rank * 2 + copy; ranks run 9 J Q K 10 A, suits C D H S.
const JD := 14
const QS := 40
const KH := 30
const QH := 28
const AH := 34
const TH := 32
const NINE_H := 24
const KC := 6

const PARTNERS := [
	["Bid what you and your partner can score together. The highest bidder names trump.", "bid"],
	["Everyone lays down melds: sets of cards that score before play starts.", [JD, QS, KH, QH]],
	["Win tricks. Follow suit and beat the best card if you can. If you have none, play a trump.", [AH, TH, KH]],
]
const TWO := [
	["Your melds score once, when the deal starts.", [JD, QS, KH, QH]],
	["While the stock has cards, play anything. The winner draws first.", [KC, NINE_H]],
	["When the stock is empty, follow suit and beat the lead if you can. If you have none, play a trump.", [AH, TH, KH]],
]
const MELDS := [["Run: A 10 K Q J of trump", "150"], ["King and queen of trump", "40"], ["King and queen of another suit", "20"],
	["Four aces, one of each suit", "100"], ["Four kings", "80"], ["Four queens", "60"], ["Four jacks", "40"],
	["Pinochle: queen of spades, jack of diamonds", "40"], ["Nine of trump", "10"]]
const DOUBLES := [["Double run", "1500"], ["All eight aces", "1000"], ["All eight kings", "800"], ["All eight queens", "600"],
	["All eight jacks", "400"], ["Double pinochle", "300"]]
const TABLE_RULES := "The least bid is 200. If everyone else passes, the dealer must take it. A side that misses its bid loses the bid. Melds count only if your side wins a trick. The first side to 1,000 wins; if both get there, the bidders win. Of two equal cards, the first one played wins. The other players see only their own cards."

var sheets = null


static func fill(sheets_ref, v: VBoxContainer, partners: bool, why: String) -> void:
	var h := new()
	h.sheets = sheets_ref
	h._fill(v, partners, why)


func _fill(v: VBoxContainer, partners: bool, why: String) -> void:
	var f: Dictionary = sheets.fonts
	v.name = "HelpSheet"
	if why != "":  # just after a hint, its reason is what "?" is asked for
		_why(v, why)
	Look.label(v, "How to play", f["display"], 28, IVORY)
	var steps: Array = PARTNERS if partners else TWO
	for i in steps.size():
		_step(v, i + 1, steps[i][0], _bid_art() if steps[i][1] is String else _cards(steps[i][1]))
	Look.label(v, "Card points", f["display"], 22, IVORY)
	Look.label(v, "Ace 11, ten 10, king 4, queen 3, jack 2, nine 0. The last trick adds 10.", f["ui"], 18, IVORY)
	Look.label(v, "Melds", f["display"], 22, IVORY)
	for row in MELDS + (DOUBLES if partners else []):
		_worth(v, row[0], row[1])
	Look.label(v, "Marks on the table", f["display"], 22, IVORY)
	_key(v, _card(AH, true), "Raised card", "a meld, the winning card or a hint" if partners else "you can play it")
	_key(v, _card(KC, false, true), "Pale card", "you cannot play it now")
	if partners:
		_key(v, _card(TH, true, false, "Try"), "Try", "the card the hint points at")
		_key(v, Marks.make("suit", 40, INK, "S"), "Suit in a circle", "this is trump")
		_key(v, _plate(), "Bright frame", "the player whose turn it is")
		_key(v, _meter(), "Bar", "how close the bidders are to their bid")
		Look.label(v, "Table rules", f["display"], 22, IVORY)
		Look.label(v, TABLE_RULES, f["ui"], 18, IVORY)
	if why == "":
		_why(v, NO_HINT)


func _why(v: VBoxContainer, text: String) -> void:
	Look.label(v, "Why?", sheets.fonts["display"], 22, IVORY)
	Look.label(v, text, sheets.fonts["ui"], 18, IVORY).name = "WhyLabel"


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), sheets.fonts["score"], 30, BRASS, HORIZONTAL_ALIGNMENT_LEFT, false)
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	num.custom_minimum_size.x = 22
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	Look.label(col, text, sheets.fonts["ui"], 18, IVORY)
	col.add_child(art)


func _cards(ids: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in ids:
		row.add_child(_card(c))
	return row


func _card(c: int, lifted: bool = false, dim: bool = false, badge: String = "") -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], sheets.host.table.look)
	f.custom_minimum_size = MINI if badge == "" else Vector2(46, 65)
	f.lifted = lifted
	f.dimmed = dim
	f.badge = badge
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _bid_art() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for s in ["S", "H", "C", "D"]:
		row.add_child(Marks.make("suit", 34, Color("#B3261E") if s in ["H", "D"] else INK, s))
	return row


func _worth(v: VBoxContainer, what: String, points: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	Look.label(row, what, sheets.fonts["ui"], 18, IVORY)
	var p := Look.label(row, points, sheets.fonts["score"], 19, BRASS, HORIZONTAL_ALIGNMENT_RIGHT, false)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END


func _key(v: VBoxContainer, art: Control, what: String, means: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_to_group("help_key")
	row.accessibility_name = "%s: %s" % [what, means]
	v.add_child(row)
	var holder := MarginContainer.new()  # raised cards stand above their own box
	holder.add_theme_constant_override("margin_top", 12)
	holder.custom_minimum_size.x = 64
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(art)
	row.add_child(holder)
	var l := Look.label(row, "%s: %s" % [what, means], sheets.fonts["ui"], 18, IVORY)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _plate() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(NAVY_DEEP, 10, BRASS, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 4, 8, 4)))
	Look.label(p, "Left", sheets.fonts["bold"], 16, IVORY, HORIZONTAL_ALIGNMENT_CENTER, false)
	return p


func _meter() -> Control:
	var m := Meter.new()
	m.setup(sheets.fonts["bold"])
	m.caption.visible = false
	m.custom_minimum_size = Vector2(60, 24)
	m.bid = 100
	m.meld = 30
	m.taken = 40
	return m
