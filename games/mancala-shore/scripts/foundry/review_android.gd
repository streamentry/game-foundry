extends RefCounted
## Vendored from shared/foundry-kit — foundry-kit v1 (2026-12-19). Edit there, then run tools/sync_foundry_kit.py.
## Google Play's in-app review, called from GDScript, so no Kotlin plugin is needed. The library
## is added to Android builds by addons/foundry_review. Google decides whether anything appears.

const FACTORY := "com.google.android.play.core.review.ReviewManagerFactory"
const ON_COMPLETE := "com.google.android.gms.tasks.OnCompleteListener"

# Kept while Google's call is running, or the callback would be freed before it is used.
static var _held: Array = []


## False when Google's library is not in the build, so a game without the add-on never spends its attempt.
static func supported() -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") \
			or not ClassDB.class_has_method("JavaClassWrapper", "create_sam_callback"):
		return false
	return Engine.get_singleton("JavaClassWrapper").wrap(FACTORY) != null


## True when the request was started. A failure is silent and never retried.
static func request_review() -> bool:
	if not supported():
		return false
	var wrapper: Object = Engine.get_singleton("JavaClassWrapper")
	var factory: Object = wrapper.wrap(FACTORY)
	var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
	if factory == null or activity == null:
		return false
	var manager: Variant = factory.create(activity)
	if manager == null:
		return false
	var ready := func(task: Object) -> void:
		if task != null and task.isSuccessful():
			manager.launchReviewFlow(activity, task.getResult())
		_held.clear()
	var listener: Object = wrapper.create_sam_callback(ON_COMPLETE, ready)
	if listener == null:
		return false
	_held = [manager, activity, listener, ready]
	manager.requestReviewFlow().addOnCompleteListener(listener)
	return true
