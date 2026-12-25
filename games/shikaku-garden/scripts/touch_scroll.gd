extends RefCounted
## Lets a finger that starts on a button scroll the page under it. Godot's buttons keep every
## touch to themselves, so a page full of buttons scrolled only from its empty edges. The
## button gives up its press by itself once the page starts to move.

## Canvas units a finger may move before a tap becomes a scroll.
const TAP_SLOP: int = 10


## Covers the buttons `scroll` holds now and those added later.
static func attach(scroll: ScrollContainer) -> void:
    scroll.scroll_deadzone = TAP_SLOP
    _watch(scroll)


static func _watch(node: Node) -> void:
    if node is BaseButton:
        (node as BaseButton).mouse_filter = Control.MOUSE_FILTER_PASS
    if not node.child_entered_tree.is_connected(_watch):
        node.child_entered_tree.connect(_watch)
    for child in node.get_children():
        _watch(child)
