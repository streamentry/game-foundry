extends RefCounted
## Turns a pointer drag into a swipe direction. Pure, so tests can cover it.

const MIN_SWIPE_PX: float = 40.0


## Returns "left", "right", "up", "down", or "" when the drag is too short.
## The dominant axis decides; a perfect diagonal counts as vertical.
static func direction_for(delta: Vector2) -> String:
    if delta.length() < MIN_SWIPE_PX:
        return ""
    if absf(delta.x) > absf(delta.y):
        return "right" if delta.x > 0.0 else "left"
    return "down" if delta.y > 0.0 else "up"
