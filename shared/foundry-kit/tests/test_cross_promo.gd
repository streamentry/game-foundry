extends SceneTree

const Promo = preload("res://cross_promo.gd")
const Siblings = preload("res://catalog_siblings.gd")

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _initialize() -> void:
	check(Siblings.ENTRIES.size() >= 20, "generated catalog has live siblings")

	var ios_recs := Promo.recommendations_for("spades-table", "ios", 4)
	check(ios_recs.size() == 4, "returns 4 recommendations for spades-table on iOS")
	for rec in ios_recs:
		check(rec["slug"] != "spades-table", "never recommends host game itself")
		check(
			str(rec["url"]).begins_with("https://apps.apple.com/") or str(rec["url"]).begins_with("https://runlumi.app/games/"),
			"valid https store/web URL on iOS"
		)
	# Same-family card games should come first
	check(ios_recs[0]["family"] == "card", "prioritizes same-family card sibling first")

	var android_recs := Promo.recommendations_for("kakuro-compass", "android", 4)
	check(android_recs.size() == 4, "returns 4 recommendations on Android")
	for rec in android_recs:
		check(rec["slug"] != "kakuro-compass", "excludes kakuro-compass")
		check(
			str(rec["url"]).begins_with("https://play.google.com/") or str(rec["url"]).begins_with("https://runlumi.app/games/"),
			"valid https Play/web URL on Android"
		)

	print("test_cross_promo failures = ", failures)
	quit(1 if failures else 0)
