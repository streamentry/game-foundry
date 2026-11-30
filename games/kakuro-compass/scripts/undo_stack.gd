extends RefCounted
## Pure undo bookkeeping. The caller owns the history Array; these functions only
## add and remove snapshots. Snapshots are copies, so later board edits never alter them.


static func push(history: Array, entries: Array, limit: int = 50) -> void:
    history.append(entries.duplicate())
    while history.size() > limit:
        history.pop_front()


static func pop(history: Array) -> Array:
    if history.is_empty():
        return []
    return history.pop_back()
