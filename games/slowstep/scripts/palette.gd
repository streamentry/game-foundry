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

## High-contrast mode (Menu toggle). Lighter paper and panels, ink-black type and
## borders, and a darker wash so loose and smudged marks read in bright light.
## Every HC_TEXT_PAIRS entry must reach 7:1 (test_contrast.gd).
const HC_PAPER: Color = Color("f7f7ec")
const HC_PANEL: Color = Color("ffffff")
const HC_INK: Color = Color("111315")
const HC_WASH: Color = Color("4a5a63")
const HC_BORDER: Color = HC_INK
const HC_DISABLED_TEXT: Color = Color("3a3f44")

const HC_TEXT_PAIRS: Array = [
    [HC_INK, HC_PAPER, "high contrast title and labels on paper"],
    [HC_INK, HC_PANEL, "high contrast message, hint and overlay text on panel"],
    [HC_INK, BUTTON, "high contrast button text, normal"],
    [HC_INK, BUTTON_HOVER, "high contrast button text, hover"],
    [HC_INK, BUTTON_PRESSED, "high contrast button text, pressed"],
    [HC_DISABLED_TEXT, BUTTON_DISABLED, "high contrast button text, disabled"],
]
