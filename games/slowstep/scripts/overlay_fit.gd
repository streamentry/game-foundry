extends RefCounted
## Sizes the first-run How to play card to its content. The card is as tall as its
## title, text and button need, centred, and never taller than 90% of the screen.
## The text scrolls inside the card only when the screen cannot hold all of it.

const SCREEN_FRACTION: float = 0.9
const MIN_LAID_OUT_W: float = 100.0


static func fit(view: Vector2, card: PanelContainer, scroll: ScrollContainer, body: Label, max_w: float) -> void:
	var w: float = minf(view.x * SCREEN_FRACTION, max_w)
	# Whole pixels: the card's minimum size rounds up, so a fractional fit would overshoot.
	var h_max: float = floorf(view.y * SCREEN_FRACTION)
	# Measure the chrome (title, button, margins) with no text reserved.
	scroll.custom_minimum_size.y = 0.0
	var chrome: float = ceilf(card.get_combined_minimum_size().y)
	var room: float = maxf(0.0, h_max - chrome)
	# A wrapped label only knows its height once it has a width. Until then hold the
	# whole room; the label's resized signal fits the card again.
	var text_h: float = room
	if body.size.x > MIN_LAID_OUT_W:
		text_h = body.get_combined_minimum_size().y
	var scroll_h: float = floorf(minf(text_h, room))
	scroll.custom_minimum_size.y = scroll_h
	var h: float = chrome + scroll_h
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5
