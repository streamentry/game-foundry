## Low-storage-safe saves (QA checklist P1). Saves write a temporary file and then rename it
## over the real one, so an app kill never leaves half a save. On a full phone a write can
## still come up short; `verified()` reads the temporary file back and only lets the rename
## happen when it holds exactly what was meant to be written. Otherwise it deletes the
## temporary file and the previous save stays as it was.
extends RefCounted


static func verified(temporary: String, expected: String) -> bool:
	var ok := FileAccess.file_exists(temporary) and FileAccess.get_file_as_string(temporary) == expected
	if not ok and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
	return ok


## Writes `text` to `path` the safe way: a temporary file, read back, then renamed over the
## old file. Returns false (and leaves the old file as it was) when any step fails.
static func write_text(path: String, text: String) -> bool:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	file.close()
	if not verified(temporary, text):
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(path)) == OK
