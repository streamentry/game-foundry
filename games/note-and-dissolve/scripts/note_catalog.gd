extends RefCounted
## Thought labels: group, identifying shape and button text. Pure data.
## Colours and drawing live in palette.gd and courtyard_board.gd.

const WANTING: String = "wanting"
const PLANNING: String = "planning"
const ANGER: String = "anger"
const WORRY: String = "worry"
const REMEMBERING: String = "remembering"

const GROUP_CRAVING: String = "craving"
const GROUP_AVERSION: String = "aversion"
const GROUP_NEUTRAL: String = "neutral"

## Button order on screen.
const ALL: Array = [WANTING, PLANNING, ANGER, WORRY, REMEMBERING]
## Order in which labels join a session as its label set grows. Neutral comes first,
## so every session has at least one thought that cannot be grabbed or struck.
const ORDER: Array = [REMEMBERING, WANTING, ANGER, PLANNING, WORRY]

## Relative arrival weights per label.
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


static func first_of_group(labels: Array, group: String) -> String:
    for label in labels:
        if group_of(String(label)) == group:
            return String(label)
    return ""
