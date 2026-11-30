extends RefCounted
## Colours for Slowstep (DESIGN.md palette plus control states). Every text colour
## is listed in TEXT_PAIRS with the background it sits on, so test_contrast.gd can
## check the 4.5:1 minimum. WASH and CAUTION are never used for text.
## Identity: a lichen-green ground, ink, and a moss accent used for borders and trees.

const PAPER: Color = Color("e9ead3")
const PANEL: Color = Color("dfe3c2")
const INK: Color = Color("2b2f33")
const WASH: Color = Color("7d8f99")
const MOSS: Color = Color("4f6340")
const CAUTION: Color = Color("9c5a3c")
const BUTTON: Color = Color("f4f6e4")
const BUTTON_HOVER: Color = Color("e6ebc9")
const BUTTON_PRESSED: Color = Color("d4dbb0")
const BUTTON_DISABLED: Color = Color("dadfc6")
const DISABLED_TEXT: Color = Color("55595e")
const TRACK: Color = Color("d4d9ba")
const GRABBER: Color = Color("6e7377")
const MIST: Color = Color("ffffff")

const TEXT_PAIRS: Array = [
    [INK, PAPER, "title and labels on paper"],
    [INK, PANEL, "message, hint and overlay text on panel"],
    [INK, BUTTON, "button text, normal"],
    [INK, BUTTON_HOVER, "button text, hover"],
    [INK, BUTTON_PRESSED, "button text, pressed"],
    [DISABLED_TEXT, BUTTON_DISABLED, "button text, disabled"],
]
