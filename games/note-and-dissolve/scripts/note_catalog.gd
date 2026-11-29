extends RefCounted
## Thought labels: group, identifying shape and button text. Pure data.
## Colours and drawing live in courtyard_board.gd.

const WANTING: String = "wanting"
const PLANNING: String = "planning"
const ANGER: String = "anger"
const WORRY: String = "worry"
const REMEMBERING: String = "remembering"

const GROUP_CRAVING: String = "craving"
const GROUP_AVERSION: String = "aversion"
const GROUP_NEUTRAL: String = "neutral"

const ALL: Array = [WANTING, PLANNING, ANGER, WORRY, REMEMBERING]

## Relative arrival weights per label (sum 20). Same seed gives the same labels at any pace.
const WEIGHTS: Dictionary = {
    WANTING: 5,
    PLANNING: 4,
    ANGER: 4,
    WORRY: 4,
    REMEMBERING: 3,
}

const INFO: Dictionary = {
    WANTING: {"group": GROUP_CRAVING, "shape": "circle", "text": "Wanting"},
    PLANNING: {"group": GROUP_CRAVING, "shape": "diamond", "text": "Planning"},
    ANGER: {"group": GROUP_AVERSION, "shape": "star", "text": "Anger"},
    WORRY: {"group": GROUP_AVERSION, "shape": "jagged arrow", "text": "Worry"},
    REMEMBERING: {"group": GROUP_NEUTRAL, "shape": "square", "text": "Remembering"},
}


static func is_known(label: String) -> bool:
    return INFO.has(label)


static func group_of(label: String) -> String:
    if not INFO.has(label):
        return ""
    return String(INFO[label]["group"])


static func shape_of(label: String) -> String:
    if not INFO.has(label):
        return ""
    return String(INFO[label]["shape"])


static func text_of(label: String) -> String:
    if not INFO.has(label):
        return ""
    return String(INFO[label]["text"])
