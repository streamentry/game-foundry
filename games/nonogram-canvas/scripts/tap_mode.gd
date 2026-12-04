extends RefCounted
## What a tap on a square does. Cycle is the default: unknown, filled, crossed empty.
## Fill and Cross only toggle their own value, so a run of taps on one mode never
## passes through the other marks.
const CYCLE:int=0
const FILL:int=1
const CROSS:int=2
const COUNT:int=3

## The mark a square takes after a tap in this mode. Cell values: 0 unknown, 1 filled, 2 crossed.
static func next_value(mode:int,current:int)->int:
    if mode==FILL:
        return 0 if current==1 else 1
    if mode==CROSS:
        return 0 if current==2 else 2
    return (current+1)%3

static func next_mode(mode:int)->int:
    return (mode+1)%COUNT

## Button text for the mode. Translated through the game's string table, like the other pure scripts.
static func label(mode:int)->String:
    if mode==FILL:
        return _t("Tap: ■ fill")
    if mode==CROSS:
        return _t("Tap: × cross")
    return _t("Tap: ■ × · cycle")

## A saved mode from settings: a whole number 0..2, otherwise Cycle.
static func valid(mode:Variant)->int:
    if typeof(mode) not in [TYPE_INT,TYPE_FLOAT]:return CYCLE
    var n:float=float(mode)
    if not is_finite(n) or floorf(n)!=n or n<0.0 or n>float(CROSS):return CYCLE
    return int(n)

static func _t(text:String)->String:
    return str(TranslationServer.translate(text))
