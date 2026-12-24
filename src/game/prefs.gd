class_name Prefs
## The settings: key, label, choices and default index. Stored as plain indices.

const LEVELS := ["Off", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10"]
const FPS := [0, 30, 60, 90, 120, 144]
const ROWS := [
	["music", "Music", LEVELS, 6],
	["sfx", "Sound effects", LEVELS, 8],
	["vibrate", "Vibration", ["Off", "On"], 1],
	["shake", "Screen shake", ["Off", "Low", "Full"], 2],
	["quality", "Graphics", ["Battery saver", "Balanced", "High"], 1],
	["fps", "Frame rate", ["Match screen", "30", "60", "90", "120", "144"], 0],
	["swap", "Touch layout", ["Stick left", "Stick right"], 0],
	["buttons", "Touch buttons", ["Small", "Medium", "Large"], 1],
]
const BUTTON_SCALE := [0.85, 1.0, 1.2]
const SHAKE_SCALE := [0.0, 0.5, 1.0]

## Any saved values in, a complete valid set out.
static func clean(v: Dictionary) -> Dictionary:
	var out := {}
	for r in ROWS:
		var x = v.get(r[0], r[3])
		out[r[0]] = clampi(int(x), 0, r[2].size() - 1) if x is int or x is float or x is bool else r[3]
	return out
