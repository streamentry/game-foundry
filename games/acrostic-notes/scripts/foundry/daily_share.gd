extends RefCounted
## Vendored from shared/foundry-kit — foundry-kit v1 (2026-12-19). Edit there, then run tools/sync_foundry_kit.py.
## Deterministic, zero-server, spoiler-free Daily Challenge share card builder.
## Produces plain text safe for WhatsApp / iMessage / email with zero personal data.

static func utc_date_string(date_dict: Dictionary = {}) -> String:
	var d := date_dict if not date_dict.is_empty() else Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1))]


static func deterministic_daily_seed(game_slug: String, utc_date: String) -> int:
	# Stable FNV-1a 32-bit hash over "<slug>:<YYYY-MM-DD>" so every device gets the same board.
	var text := "%s:%s" % [game_slug, utc_date]
	var h: int = 2166136261
	for b in text.to_utf8_buffer():
		h = int((h ^ int(b)) * 16777619) & 0x7fffffff
	return h


static func build_share_card(
	game_name: String,
	game_slug: String,
	utc_date: String,
	summary_line: String,
	hints_used: int = 0,
	include_link: bool = true
) -> String:
	var clean_summary := summary_line.strip_edges()
	var hint_note := "No hints" if hints_used <= 0 else ("%d hint" % hints_used if hints_used == 1 else "%d hints" % hints_used)
	var lines: Array[String] = [
		"%s · %s" % [game_name.strip_edges(), utc_date],
		"%s · %s" % [clean_summary, hint_note],
		"Same daily board on every phone — no ads, works offline.",
	]
	if include_link and not game_slug.strip_edges().is_empty():
		lines.append("https://runlumi.app/games/%s/" % game_slug.strip_edges())
	return "\n".join(lines)
