class_name AndroidFps
## Asks Android for a display mode that can show the chosen frame rate (90/120/144 Hz).
## Android 15 defaults games to 60 Hz, so without this the FPS setting would be capped.
## Implemented by com.godot.game.RefreshRate in the Gradle build (tools/android).

static var _max_hz := -1

static func _helper():
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return null
	var cls = JavaClassWrapper.wrap("com.godot.game.RefreshRate")
	return cls

static func _activity():
	var rt = Engine.get_singleton("AndroidRuntime")
	return rt.getActivity() if rt else null

static func request(fps: int) -> void:
	var h = _helper()
	if h == null:
		return
	var act = _activity()
	if act:
		h.request(act, float(fps))

## Highest refresh rate the panel supports (not just the current mode).
static func max_hz() -> int:
	if _max_hz > 0:
		return _max_hz
	var h = _helper()
	if h == null:
		return -1
	var act = _activity()
	if act:
		_max_hz = int(round(h.maxRefreshRate(act)))
	return _max_hz
