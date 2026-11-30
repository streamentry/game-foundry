extends RefCounted
## Colours for Slowstep (DESIGN.md palette plus control states). Every text colour
## is listed in TEXT_PAIRS with the background it sits on, so test_contrast.gd can
## check the 4.5:1 minimum. WASH and CAUTION are never used for text.

const PAPER: Color = Color("efebe1")
const PANEL: Color = Color("e6e0d2")
const INK: Color = Color("2b2f33")
const WASH: Color = Color("7d8f99")
const MOSS: Color = Color("6f7f5f")
const CAUTION: Color = Color("9c5a3c")
const BUTTON: Color = Color("f7f4ec")
const BUTTON_HOVER: Color = Color("ebe5d5")
const BUTTON_PRESSED: Color = Color("d9d1be")
const BUTTON_DISABLED: Color = Color("d6d0c0")
const DISABLED_TEXT: Color = Color("55595e")
const TRACK: Color = Color("d6d0c0")
const GRABBER: Color = Color("6e7377")

const TEXT_PAIRS: Array = [
    [INK, PAPER, "title and labels on paper"],
    [INK, PANEL, "message, hint and overlay text on panel"],
    [INK, BUTTON, "button text, normal"],
    [INK, BUTTON_HOVER, "button text, hover"],
    [INK, BUTTON_PRESSED, "button text, pressed"],
    [DISABLED_TEXT, BUTTON_DISABLED, "button text, disabled"],
]
