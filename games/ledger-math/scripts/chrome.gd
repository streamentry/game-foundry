extends RefCounted
## Button and tile skins for Ledger: the rounded keys and the number tiles.
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")


static func dress(b: Button, kind: String, pt: int, font: Font) -> void:
	var fill := P.SHEET
	var edge := P.LEDGER
	var ink := P.NAVY
	if kind == "primary":
		fill = P.LEDGER
		ink = P.SHEET
	var pad := Vector4(16, 6, 16, 6)
	var states := {
		"normal": Look.box(fill, 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(fill.lightened(0.08) if kind == "primary" else Color("#F3EEDB"), 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(fill.darkened(0.12) if kind == "primary" else P.LAMP, 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(P.PAPER, 12, P.RULE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(P.NAVY, 12),
		"ink": ink,
		"ink_disabled": P.GREY_INK,
	}
	if kind == "chip":
		states["normal"] = Look.box(P.SHEET, 24, P.LEDGER, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(16, 6, 16, 6))
		states["hover"] = Look.box(Color("#F3EEDB"), 24, P.LEDGER, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(16, 6, 16, 6))
		states["pressed"] = Look.box(P.LAMP, 24, P.LEDGER, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(16, 6, 16, 6))
		states["focus"] = Look.focus_ring(P.NAVY, 24)
	Look.dress(b, states, font, pt)


static func dress_tile(b: Button, used: bool, font: Font, size_px: int) -> void:
	var fill := P.PAPER if used else P.SHEET
	var edge := P.RULE if used else P.LEDGER
	var ink := P.GREY_INK if used else P.NAVY
	var pad := Vector4(4, 4, 4, 4)
	var states := {
		"normal": Look.box(fill, 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(P.LAMP, 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(P.LAMP, 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(P.NAVY, 12),
		"ink": ink,
	}
	Look.dress(b, states, font, size_px)
