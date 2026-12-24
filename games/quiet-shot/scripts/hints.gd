extends RefCounted
## Pure hint logic for Quiet Shot (contract in hint_log.gd).
## There are no wrong marks, so a hint never reports a mistake. One step is one aim
## adjustment toward the authored working angle: a 5-degree turn while the aim is
## 5 or more degrees away, otherwise a 1-degree fine step, and the exact working
## angle once it is within one fine step. An aim that already clears every target
## gets "none": fire once.

const Rules = preload("res://scripts/ray_rules.gd")
const COARSE: float = 5.0
const FINE: float = 1.0


## `angle` is the current aim; `solution_angle` is the level's authored working angle.
static func next_hint(level: Dictionary, angle: float, solution_angle: float) -> Dictionary:
    if bool(Rules.simulate(level, angle)["won"]):
        return {"kind": "none", "cells": [], "area": [], "step": 0.0,
            "text": _t("This aim lights every lantern. Fire once to finish.")}
    var gap: float = solution_angle - angle
    var distance: float = absf(gap)
    var direction: float = 1.0 if gap > 0.0 else -1.0
    var step: float = COARSE if distance >= COARSE else FINE
    var value: float = solution_angle if distance <= step else angle + direction * step
    var side: String = _t("right") if direction > 0.0 else _t("left")
    var degrees: int = roundi(distance)
    var about: String = _t("about %d°") % degrees if degrees >= 1 else _t("less than 1°")
    var reached: bool = bool(Rules.simulate(level, value)["won"])
    var after: String = _t("This lights every lantern. Fire once.") if reached \
        else _t("Tap Hint again for the next step.")
    return {"kind": "reveal", "cells": [], "area": [],
        "value": value, "step": direction * step,
        "text": _t("Aim a little further %s: %s from where you are. Tap Hint again to move the aim.") % [side, about],
        "reveal_text": _t("Aim moved %s to %.0f°. %s") % [side, value, after]}


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
