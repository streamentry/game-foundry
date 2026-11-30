extends RefCounted
## Colour tokens for the standard and high-contrast palettes. DESIGN.md section 2 lists
## the contrast figures; tests/test_palette.gd recomputes every text pair from these values.
## Only text and the tile edge change in high contrast. Tile shapes, names and tier numbers
## already carry state, so colour is never the only signal in either palette.

const STANDARD: Dictionary = {
	"bg": Color("#F4F1E9"), "surface": Color("#E6E0D2"), "surface_alt": Color("#D8D1C0"),
	"ink": Color("#1F2933"), "ink_muted": Color("#4B5563"),
	"accent": Color("#0F5E58"), "accent_text": Color("#0F5E58"), "accent_ink": Color("#FFFFFF"),
	"empty": Color("#ECE7DB"), "thread": Color("#DCEBE6"),
	"noise": [Color("#FBF1D2"), Color("#F7DCC4"), Color("#F1C7C0")],
	"focus": [Color("#9FD3C6"), Color("#5FA89A"), Color("#2A7568"), Color("#0F5E58")],
	"focus_ink": [Color("#1F2933"), Color("#1F2933"), Color("#FFFFFF"), Color("#FFFFFF")],
	"doom": Color("#BDB6A8"), "doom_ink": Color("#2F2A24"),
	"aura": Color("#9A4A07"),
	"edge": Color("#8A8170"), "edge_width": 1,
}

const HIGH_CONTRAST: Dictionary = {
	"bg": Color("#F4F1E9"), "surface": Color("#E6E0D2"), "surface_alt": Color("#D8D1C0"),
	"ink": Color("#000000"), "ink_muted": Color("#1F2933"),
	"accent": Color("#0F5E58"), "accent_text": Color("#0B4F4A"), "accent_ink": Color("#FFFFFF"),
	"empty": Color("#ECE7DB"), "thread": Color("#DCEBE6"),
	"noise": [Color("#FBF1D2"), Color("#F7DCC4"), Color("#F1C7C0")],
	"focus": [Color("#9FD3C6"), Color("#5FA89A"), Color("#1F5B53"), Color("#0F5E58")],
	"focus_ink": [Color("#000000"), Color("#000000"), Color("#FFFFFF"), Color("#FFFFFF")],
	"doom": Color("#BDB6A8"), "doom_ink": Color("#000000"),
	"aura": Color("#7A3E06"),
	"edge": Color("#4A4336"), "edge_width": 2,
}


static func for_mode(high_contrast: bool) -> Dictionary:
	return HIGH_CONTRAST if high_contrast else STANDARD
