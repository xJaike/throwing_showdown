class_name InputQueue
extends RefCounted
## Host side: turns one client's packets into one input per tick. Presses travel as running
## counters, so a button press survives any lost packet.

const ACTIONS := ["grab", "jump", "power"]
const MAX_WAITING := 6
var ack := 0                    # newest input used
var _queue: Array = []
var _newest := 0
var _counts := [0, 0, 0]
var _stick := Vector2.ZERO
var _starved := 0

func add(frames: Array) -> void:
	for f in frames:
		if f.seq > _newest and f.seq < _newest + 100000:
			_newest = f.seq
			_queue.append(f)

func next() -> Dictionary:
	while _queue.size() > MAX_WAITING:      # a burst after a stall: skip ahead, counters keep presses
		_queue.pop_front()
	var out := {"x": _stick.x, "z": _stick.y, "grab": false, "jump": false, "power": false}
	if _queue.is_empty():
		_starved += 1
		if _starved > 20:
			_stick = Vector2.ZERO
		return out
	_starved = 0
	var f: Dictionary = _queue.pop_front()
	ack = f.seq
	_stick = Vector2(f.x, f.z)
	out.x = f.x
	out.z = f.z
	for i in 3:
		out[ACTIONS[i]] = f.c[i] != _counts[i]
		_counts[i] = f.c[i]
	return out
