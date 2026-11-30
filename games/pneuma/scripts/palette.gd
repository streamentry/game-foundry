extends RefCounted
## Pneuma colours from DESIGN.md, plus every text/background pair the game
## draws. test_contrast.gd requires each pair to reach 4.5:1.

const PAPER: Color = Color("#ddedee")          ## aqua mist ground
const PANEL: Color = Color("#f3f9f8")          ## pale mist white: buttons, panels, board
const INK: Color = Color("#163c40")            ## deep teal ink
const TEAL: Color = Color("#2f6f73")           ## accent: kite, button edges, lift and air fills
const TEAL_HOVER: Color = Color("#d6e9e7")     ## button face on hover
const TEAL_DEEP: Color = Color("#24565a")      ## pressed button face and focus ring
const TEAL_SOFT: Color = Color("#7fafac")      ## soft 2 px panel and board borders
const KRAFT: Color = Color("#8e7a4c")          ## gate pillars, halo (deepened from #c9b98f for 3:1 on paper)
const RUST: Color = Color("#a8432a")           ## crash cross and high Air fill
const MIST: Color = Color("#528c8a")           ## guide ring disc (3:1 on paper)
const DISABLED: Color = Color("#3e5557")       ## disabled button text and locked-course label
const DISABLED_FACE: Color = Color("#d3e2e1")  ## disabled button face
const FOCUS: Color = TEAL_DEEP                 ## keyboard focus ring

## [text colour, background colour, where it is used]
const TEXT_PAIRS: Array = [
	[INK, PAPER, "page text, labels, status and hints"],
	[INK, PANEL, "button text, normal and focus state"],
	[INK, TEAL_HOVER, "button text, hover state"],
	[PANEL, TEAL_DEEP, "button text, pressed state"],
	[DISABLED, DISABLED_FACE, "button text, disabled state (locked courses)"],
]
