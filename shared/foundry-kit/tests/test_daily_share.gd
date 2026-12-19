extends SceneTree

const Share = preload("res://daily_share.gd")

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _initialize() -> void:
	var date_str := Share.utc_date_string({"year": 2026, "month": 12, "day": 19})
	check(date_str == "2026-12-19", "formats ISO UTC date")

	var s1 := Share.deterministic_daily_seed("kakuro-compass", "2026-12-19")
	var s2 := Share.deterministic_daily_seed("kakuro-compass", "2026-12-19")
	var s3 := Share.deterministic_daily_seed("kakuro-compass", "2026-12-20")
	var s4 := Share.deterministic_daily_seed("spades-table", "2026-12-19")
	check(s1 == s2 and s1 > 0, "daily seed is deterministic and positive")
	check(s1 != s3, "different day yields different seed")
	check(s1 != s4, "different game yields different seed")

	var card := Share.build_share_card("Kakuro Compass", "kakuro-compass", "2026-12-19", "Board solved cleanly", 0, true)
	check(card.find("Kakuro Compass · 2026-12-19") != -1, "includes game name and date")
	check(card.find("No hints") != -1, "includes zero-hint phrasing")
	check(card.find("https://runlumi.app/games/kakuro-compass/") != -1, "includes canonical web link")

	var card_no_link := Share.build_share_card("Spades Table", "spades-table", "2026-12-19", "Won 500-340", 1, false)
	check(card_no_link.find("1 hint") != -1, "singular hint phrasing")
	check(card_no_link.find("https://") == -1, "omits link when requested")

	print("test_daily_share failures = ", failures)
	quit(1 if failures else 0)
