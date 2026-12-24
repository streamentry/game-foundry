extends RefCounted
## The harbour's light for each chapter. The twenty chapters follow one day and into winter,
## so the painted water and the header scene follow them: dawn, noon, dusk, night, winter.

const LIGHTS := ["dawn", "noon", "dusk", "night", "winter"]
## Last chapter (zero-based) of each light, matched to the names in chapters.gd.
const LAST_CHAPTER := [3, 8, 11, 15, 19]


static func phase_of(chapter: int) -> int:
	for i in range(LAST_CHAPTER.size()):
		if chapter <= LAST_CHAPTER[i]:
			return i
	return LAST_CHAPTER.size() - 1


## Loaded when needed, not preloaded: ten paintings at once would cost about 25 MB of memory.
static func water(phase: int) -> Texture2D:
	return load("res://assets/art/water-%s.png" % LIGHTS[clampi(phase, 0, LIGHTS.size() - 1)])


static func scene(phase: int) -> Texture2D:
	return load("res://assets/art/scene-%s.png" % LIGHTS[clampi(phase, 0, LIGHTS.size() - 1)])
