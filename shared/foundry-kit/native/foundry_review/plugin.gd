@tool
extends EditorPlugin
## Adds Google's in-app review library to Android exports. iOS needs nothing here: Godot embeds
## the framework named in foundry_review.gdextension.

const PLAY_REVIEW := "com.google.android.play:review:2.0.2"

var _exporter: AndroidReview


func _enter_tree() -> void:
	_exporter = AndroidReview.new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
	_exporter = null


class AndroidReview extends EditorExportPlugin:
	func _get_name() -> String:
		return "FoundryReview"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([PLAY_REVIEW])
