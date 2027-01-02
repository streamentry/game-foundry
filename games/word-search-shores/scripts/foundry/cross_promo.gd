extends RefCounted
## Vendored from shared/foundry-kit — foundry-kit v1 (2026-12-19). Edit there, then run tools/sync_foundry_kit.py.
## Offline-safe, zero-tracking sibling game recommender ("More Quiet Games").
## Never opens during an active move/turn; strictly excludes host_slug;
## returns only live store URLs matching platform (fallback: runlumi.app/games).

const Siblings = preload("catalog_siblings.gd")


static func recommendations_for(
	host_slug: String,
	platform: String = "",
	max_items: int = 4,
	catalog_override: Array = []
) -> Array[Dictionary]:
	var entries: Array = catalog_override if not catalog_override.is_empty() else Siblings.ENTRIES
	var host_family := ""
	for item in entries:
		if str(item.get("slug", "")) == host_slug:
			host_family = str(item.get("family", ""))
			break

	var plat := platform.to_lower()
	if plat.is_empty():
		var os_name := OS.get_name().to_lower()
		if os_name == "ios":
			plat = "ios"
		elif os_name == "android":
			plat = "android"
		else:
			plat = "web"

	var same_family: Array[Dictionary] = []
	var other_family: Array[Dictionary] = []
	for item in entries:
		var slug := str(item.get("slug", ""))
		if slug.is_empty() or slug == host_slug:
			continue
		var url := _pick_url(item, plat)
		if url.is_empty():
			continue
		var card := {
			"slug": slug,
			"name": str(item.get("name", slug)),
			"family": str(item.get("family", "")),
			"tagline": str(item.get("tagline", "")),
			"url": url,
		}
		if not host_family.is_empty() and card["family"] == host_family:
			same_family.append(card)
		else:
			other_family.append(card)

	var combined: Array[Dictionary] = []
	combined.append_array(same_family)
	combined.append_array(other_family)
	if combined.size() > max_items:
		combined.resize(max_items)
	return combined


static func _pick_url(item: Dictionary, plat: String) -> String:
	if plat == "ios":
		var apple_url := str(item.get("apple_url", ""))
		if apple_url.begins_with("https://apps.apple.com/"):
			return apple_url
	elif plat == "android":
		var play_url := str(item.get("play_url", ""))
		if play_url.begins_with("https://play.google.com/"):
			return play_url
	var web_url := str(item.get("web_url", ""))
	if web_url.begins_with("https://runlumi.app/games/"):
		return web_url
	return ""
