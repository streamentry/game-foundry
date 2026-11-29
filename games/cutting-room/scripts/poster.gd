extends RefCounted
## Pure wrap generator for a finished run: genre from tile tags, a title from
## original word lists seeded by the final board, and a 1-5 star rating.
## No Node access, no randomness outside the board hash.

const Rules = preload("res://scripts/rules.gd")

const GENRES: Array = ["Action", "Drama", "Romance", "Mystery", "Thriller"]
const TITLE_FIRST: Array = [
	"Midnight", "Silent", "Golden", "Broken", "Second", "Painted", "Velvet",
	"Lonely", "Rainy", "Hollow", "Quiet", "Crimson", "Iron", "Winter",
	"Distant", "Borrowed", "Wild", "Stolen", "Amber", "Lantern", "Glass",
	"Neon", "Tin", "Harbor",
]
const TITLE_LAST: Array = [
	"Payoff", "Getaway", "Reel", "Alibi", "Cutaway", "Matinee", "Encore",
	"Stunt", "Montage", "Afterglow", "Premiere", "Rewrite", "Retake",
	"Sequel", "Overture", "Finale", "Intermission", "Flashback", "Close-Up",
	"Rooftop", "Dossier", "Ledger", "Lighthouse", "Cliffside",
]
const FALLBACK_GENRE: String = "Experimental"
const STAR_FULL: String = "★"
const STAR_EMPTY: String = "☆"
const FNV_OFFSET: int = 2166136261
const FNV_PRIME: int = 16777619


## Poster for a finished state. Returns a fresh Dictionary; the state is not changed.
static func make(state: Dictionary) -> Dictionary:
	var board: Array = (state["board"] as Array).duplicate()
	var genres: Array = genre_list(board)
	var loose: int = Rules.loose_threads(board)
	var score: int = int(state["score"])
	var rating: float = rating_for(score, loose)
	return {
		"title": title_for(board),
		"genres": genres,
		"genre": " ".join(PackedStringArray(genres)) if not genres.is_empty() else FALLBACK_GENRE,
		"rating": rating,
		"stars": stars_for(rating),
		"loose_threads": loose,
		"score": score,
		"beats": 16 - Rules.empty_cells(board).size(),
		"tagline": tagline_for(loose),
	}


## Top two genres by tag count on the board. Ties keep GENRES order.
static func genre_list(board: Array) -> Array:
	var counts: Dictionary = {}
	for g in GENRES:
		counts[g] = 0
	for id in board:
		if str(id) != "":
			for tag in Rules.tags_of(str(id)):
				counts[str(tag)] = int(counts[str(tag)]) + 1
	var ranked: Array = GENRES.duplicate()
	ranked.sort_custom(func(a: String, b: String) -> bool:
		var ca: int = int(counts[a])
		var cb: int = int(counts[b])
		return ca > cb or (ca == cb and GENRES.find(a) < GENRES.find(b)))
	var out: Array = []
	for g in ranked:
		if int(counts[g]) > 0 and out.size() < 2:
			out.append(g)
	return out


## Critic rating: clamp(1 + craft/150 - loose_threads/4, 1, 5), craft = run score.
static func rating_for(score: int, loose_threads: int) -> float:
	return clampf(1.0 + float(score) / 150.0 - float(loose_threads) / 4.0, 1.0, 5.0)


static func stars_for(rating: float) -> int:
	return clampi(roundi(rating), 1, 5)


static func star_text(stars: int) -> String:
	var n: int = clampi(stars, 1, 5)
	return STAR_FULL.repeat(n) + STAR_EMPTY.repeat(5 - n) + " (%d/5)" % n


static func tagline_for(loose_threads: int) -> String:
	if loose_threads == 0:
		return "Every thread tied off."
	if loose_threads <= 2:
		return "A loose thread or two, ready for a sequel."
	return "Too many loose threads for one audience."


## Same board always gives the same title; different boards vary.
static func title_for(board: Array) -> String:
	var seed_value: int = _hash(board)
	var first: Array = Rules.draw(seed_value, TITLE_FIRST.size())
	var last: Array = Rules.draw(int(first[1]), TITLE_LAST.size())
	return str(TITLE_FIRST[int(first[0])]) + " " + str(TITLE_LAST[int(last[0])])


static func share_text(poster: Dictionary) -> String:
	return "Cutting Room\n%s · %s · %s\n%s\nScore %d" % [
		str(poster["title"]), str(poster["genre"]), star_text(int(poster["stars"])),
		str(poster["tagline"]), int(poster["score"]),
	]


## FNV-1a over the board text, never zero so the RNG cannot stall.
static func _hash(board: Array) -> int:
	var text: String = ",".join(PackedStringArray(board))
	var h: int = FNV_OFFSET
	for b in text.to_utf8_buffer():
		h = ((h ^ int(b)) * FNV_PRIME) & Rules.MASK
	return h if h != 0 else 1
