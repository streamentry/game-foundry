extends SceneTree
## Poster checks: genre from tags, star formula with clamps, deterministic and
## varied titles, a denylist of famous film titles, and the share text format.
## The denylist lives only in this test so the shipped game never names films.
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const DENYLIST: Array = [
	"Titanic", "Casablanca", "Jaws", "Inception", "Psycho", "Vertigo", "Gladiator",
	"Goodfellas", "Top Gun", "Die Hard", "Blue Velvet", "Paper Moon",
	"Midnight Cowboy", "Sunset Boulevard", "Rear Window", "Back to the Future",
	"The Godfather", "Star Wars", "Rocky", "Chinatown", "Memento", "Alien",
]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _latin1_only(text: String) -> bool:
	for i in range(text.length()):
		if text.unicode_at(i) > 255:
			return false
	return true


func board_of(ids: Array) -> Array:
	var board: Array = []
	for i in range(Rules.CELLS):
		board.append(str(ids[i]) if i < ids.size() else "")
	return board


func random_board(seed_value: int) -> Array:
	var rng: int = Rules.seed_rng(seed_value)
	var board: Array = []
	for i in range(Rules.CELLS):
		var pick: Array = Rules.draw(rng, Rules.BASE_IDS.size())
		rng = int(pick[1])
		board.append(Rules.BASE_IDS[int(pick[0])])
	return board


func _initialize() -> void:
	_check_genre()
	_check_stars()
	_check_titles()
	_check_denylist()
	_check_share_text()
	print("Poster: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_genre() -> void:
	var action_romance: Array = board_of(["chase", "explosion", "romance", "rival"])
	expect(Poster.genre_list(action_romance) == ["Action", "Romance"] or Poster.genre_list(action_romance) == ["Action", "Thriller"],
		"top two genres come from tags, got %s" % str(Poster.genre_list(action_romance)))
	var counted: Array = Poster.genre_list(board_of(["chase", "chase", "mystery", "explosion", "clue"]))
	expect(counted == ["Action", "Mystery"], "counts tile tags across the board, got %s" % str(counted))
	var drama_only: Array = Poster.genre_list(board_of(["setup", "hero", "payoff"]))
	expect(drama_only == ["Drama"], "a single genre appears alone, got %s" % str(drama_only))
	var tie: Array = Poster.genre_list(board_of(["romance", "chase"]))
	expect(tie == ["Action", "Romance"], "ties keep the listed genre order, got %s" % str(tie))
	expect(Poster.genre_list(board_of([])).is_empty(), "an empty board has no genre")
	var poster: Dictionary = Poster.make({"board": board_of([]), "score": 0})
	expect(str(poster["genre"]) == "Experimental", "no genre falls back to Experimental")
	var rich: Dictionary = Poster.make({"board": board_of(["cult_classic", "blockbuster", "masterpiece"]), "score": 0})
	expect(str(rich["genre"]).split(" ").size() == 2, "genre string has at most two words")


func _check_stars() -> void:
	expect(is_equal_approx(Poster.rating_for(0, 0), 1.0), "empty score and no loose threads give one star")
	expect(is_equal_approx(Poster.rating_for(300, 0), 3.0), "craft 300 with no threads gives 3")
	expect(is_equal_approx(Poster.rating_for(300, 4), 2.0), "each loose thread costs a quarter star")
	expect(is_equal_approx(Poster.rating_for(0, 10), 1.0), "loose threads cannot push below 1")
	expect(is_equal_approx(Poster.rating_for(100000, 0), 5.0), "rating is capped at 5")
	expect(Poster.stars_for(Poster.rating_for(0, 12)) == 1, "clamped low rating shows one star")
	expect(Poster.stars_for(Poster.rating_for(99999, 0)) == 5, "clamped high rating shows five stars")
	expect(Poster.star_text(2) == "2/5 stars", "star text is plain text, got %s" % Poster.star_text(2))
	expect(Poster.star_text(5) == "5/5 stars", "five-star text")
	expect(Poster.star_text(1) == "1/5 stars", "one-star text")
	expect(_latin1_only(Poster.star_text(3)), "star text uses only Latin-1 characters")
	var lonely: Array = board_of(["setup", "hero", "chase", "romance"])
	expect(Rules.loose_threads(lonely) == 4, "four unpaired base beats are four loose threads")
	var tied: Array = board_of(["setup", "payoff", "hero", "flaw"])
	expect(Rules.loose_threads(tied) == 0, "paired base beats are not loose")
	var made: Dictionary = Poster.make({"board": lonely, "score": 0})
	expect(int(made["stars"]) == 1, "loose threads drop the rating to one star")
	expect(int(made["loose_threads"]) == 4, "poster reports loose threads")
	var with_montage: Array = board_of(["montage", "setup", "payoff", "montage"])
	expect(Rules.loose_threads(with_montage) == 0, "Montage tiles are never loose threads")
	expect(Poster.genre_list(board_of(["montage", "montage"])).is_empty(), "Montage tiles add no genre")
	var cut_only: Dictionary = Poster.make({"board": board_of(["montage", "montage"]), "score": 0})
	expect(str(cut_only["genre"]) == "Experimental" and int(cut_only["loose_threads"]) == 0, "a board of Montages has no genre and no loose threads")
	var plain: Dictionary = Poster.make({"board": board_of(["plot_twist", "setup", "payoff"]), "score": 300})
	var montaged: Dictionary = Poster.make({"board": board_of(["montage", "plot_twist", "setup", "payoff"]), "score": 300})
	expect(int(montaged["stars"]) == int(plain["stars"]) and is_equal_approx(Poster.rating_for(300, 0), 3.0),
		"a Montage does not change the star formula")
	expect(int(montaged["loose_threads"]) == int(plain["loose_threads"]), "a Montage adds no loose thread to the rating")


func _check_titles() -> void:
	var board: Array = random_board(4242)
	expect(Poster.title_for(board) == Poster.title_for(board.duplicate()), "same board gives the same title")
	var seen: Dictionary = {}
	for s in range(200):
		seen[Poster.title_for(random_board(s + 1))] = true
	expect(seen.size() >= 60, "different boards give varied titles, got %d distinct of 200" % seen.size())
	var title: String = Poster.title_for(board)
	expect(title.split(" ").size() == 2 and title.length() > 3, "title is two words")
	var first_ok: bool = true
	for word in Poster.TITLE_FIRST:
		first_ok = first_ok and str(word) != ""
	expect(first_ok, "title word lists are non-empty")
	var poster: Dictionary = Poster.make({"board": board, "score": 250})
	expect(str(poster["title"]) == Poster.title_for(board), "poster title matches its board")
	expect(Poster.make({"board": board, "score": 250}) == poster, "poster is deterministic for the same state")


func _check_denylist() -> void:
	# Every possible title the generator can produce, checked exhaustively.
	var bad: Array = []
	for first in Poster.TITLE_FIRST:
		for last in Poster.TITLE_LAST:
			var title: String = str(first) + " " + str(last)
			if DENYLIST.has(title):
				bad.append(title)
	expect(bad.is_empty(), "no generated title equals a denylisted film title: %s" % str(bad))
	for s in range(200):
		expect(not DENYLIST.has(Poster.title_for(random_board(s + 1))), "sampled title not denylisted")


func _check_share_text() -> void:
	var poster: Dictionary = Poster.make({"board": board_of(["setup", "payoff", "chase"]), "score": 1240})
	var text: String = Poster.share_text(poster)
	expect(text.begins_with("Cutting Room\n"), "share text starts with the game name")
	expect(text.contains(str(poster["title"])), "share text has the title")
	expect(text.contains(str(poster["genre"])), "share text has the genre")
	expect(text.contains(Poster.star_text(int(poster["stars"]))), "share text has the star line")
	expect(_latin1_only(text), "share text is ASCII plus Latin-1 only")
	expect(text.contains("Score 1240"), "share text has the score")
	expect(text.split("\n").size() == 4, "share text is four short plain lines")
	expect(not text.contains("[") and not text.contains("<"), "share text is plain text")
