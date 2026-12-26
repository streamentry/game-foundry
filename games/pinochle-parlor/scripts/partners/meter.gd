extends Control
## The bid meter: how far the calling side has come towards its bid. Meld fills the pale part,
## tricks the bright part, and the notch at the end is the bid. A check appears when it is made.

const A = preload("res://scripts/partners/auction.gd")
const TRACK := Color("#0F1528")
const MELD := Color("#8A6D32")
const TRICKS := Color("#D3AE63")
const IVORY := Color("#F1E9D6")

var caption: Label
var bid := 0
var meld := 0
var taken := 0


func setup(f: Font) -> void:
	custom_minimum_size = Vector2(0, 40)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption = Label.new()
	caption.add_theme_font_override("font", f)
	caption.add_theme_font_size_override("font_size", 17)
	caption.add_theme_color_override("font_color", IVORY)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(caption)


func show_state(st: Dictionary) -> void:
	bid = int(st["high"]) if int(st["bidder"]) >= 0 else 0
	meld = 0
	taken = 0
	var text := "No bid yet"
	if bid > 0:
		var s := A.side(st["bidder"])
		var who: String = ["We", "They"][s]
		text = "%s bid %d" % [who, bid]
		if st["phase"] in ["meld", "play", "over"]:
			meld = st["melds"][s] + st["melds"][s + 2]
			taken = st["taken"][s]
			if st["phase"] == "over":  # melds of a side without a trick do not count
				meld = st["result"]["meld"][s]
			var left := bid - meld - taken
			text = "%s bid %d · %s" % [who, bid, ("%d to go" % left) if left > 0 else "made"]
			if left <= 0 and st["won"][s] == 0:
				text = "%s bid %d · one trick to go" % [who, bid]
			if st["phase"] == "over":
				text = "%s bid %d · %s" % [who, bid, "made" if st["result"]["made"] else "missed by %d" % left]
	caption.text = text
	accessibility_name = text
	queue_redraw()


func _draw() -> void:
	var bar := Rect2(0, size.y - 12, size.x, 10)
	_pill(bar, TRACK)
	if bid <= 0:
		return
	var m := clampf(float(meld) / bid, 0.0, 1.0)
	var t := clampf(float(meld + taken) / bid, 0.0, 1.0)
	if t > 0.02:
		_pill(Rect2(bar.position, Vector2(bar.size.x * t, bar.size.y)), TRICKS)
	if m > 0.02:
		_pill(Rect2(bar.position, Vector2(bar.size.x * m, bar.size.y)), MELD)


func _pill(r: Rect2, c: Color) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(5)
	draw_style_box(b, r)
