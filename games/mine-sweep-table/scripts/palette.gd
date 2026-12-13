extends RefCounted
## Mine Sweep Table palette (see ../DESIGN.md). A light, warm-paper theme: pale paper tiles on a
## deeper paper board, deep ink text, persimmon as the one accent.

const PAGE := Color("#E8DCBF")
const PAGE_DEEP := Color("#1E2A38")
const PAPER := Color("#F1E7D0")
const PAPER_LIGHT := Color("#FBF5E6")
const TILE_LIP := Color("#B9A57A")
const TILE_EDGE := Color("#9C8760")
const DUG := Color("#D3C49C")
const DUG_EDGE := Color("#B8A67B")
const INK := Color("#1E2A38")
const SOFT_INK := Color("#46525F")
const LINE := Color("#D9CBA8")
const PERSIMMON := Color("#D9532B")
const PERSIMMON_DEEP := Color("#AE3E1C")
const SHADOW := Color(0.12, 0.16, 0.22, 0.28)
const NUMBER_INK: Array = [
	Color("#1E2A38"),   # 0 unused
	Color("#1D4F91"),   # 1 blue
	Color("#1B5530"),   # 2 green
	Color("#8F2D14"),   # 3 persimmon-brown
	Color("#5B2E86"),   # 4 plum
	Color("#7A1F2B"),   # 5 maroon
	Color("#0F5961"),   # 6 teal
	Color("#1E2A38"),   # 7 ink
	Color("#3F3F3F"),   # 8 graphite
]
