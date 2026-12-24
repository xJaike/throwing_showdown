class_name Predictor
extends RefCounted
## Client side: moves your own fighter at once, then corrects from the host's snapshots by
## replaying the inputs it had not used yet. Small corrections are eased, not snapped.

var frames: Array = []          # inputs the host has not confirmed
var error := Vector3.ZERO       # visual offset still being eased away
var _seq := 0
var _counts := [0, 0, 0]

## Records this tick's input, moves the fighter, and returns the packet to send.
func step(f: Fighter, raw: Dictionary, arena: Arena, dt: float) -> PackedByteArray:
	var input := NetCodec.quantize(raw)
	_seq += 1
	for i in 3:
		if input.get(InputQueue.ACTIONS[i], false):
			_counts[i] = (_counts[i] + 1) & 255
	frames.append({"seq": _seq, "x": input.x, "z": input.z, "c": _counts.duplicate(), "jump": input.get("jump", false)})
	if frames.size() > 120:
		frames.pop_front()
	_move(f, frames[-1], arena, dt)
	error *= 0.85
	return NetCodec.pack_inputs(frames)

func _move(f: Fighter, input: Dictionary, arena: Arena, dt: float) -> void:
	if not f.active() or f.held_by >= 0:
		return
	f.tick_timers(dt)
	f.move(input, arena, dt)

func reconcile(f: Fighter, auth: Fighter, ack: int, arena: Arena, dt: float) -> void:
	var shown := f.pos + error
	var carry := f.carry_mul
	copy(f, auth)
	f.carry_mul = carry
	frames = frames.filter(func(x): return x.seq > ack)
	for x in frames:
		_move(f, x, arena, dt)
	error = shown - f.pos
	if error.length() > 2.5 or not f.active() or f.held_by >= 0:
		error = Vector3.ZERO

const FIELDS := ["pos", "vel", "facing", "lp", "grounded", "out", "thrown", "armed", "held_item", "held_fighter",
	"held_by", "thrown_by", "throw_mod", "escape", "kos", "stun_t", "protect_t", "nograb_t", "mercy_t", "respawn_t",
	"catch_t", "shield_t", "slow_t", "cool_t", "act", "act_t", "act_len"]

static func copy(to: Fighter, from: Fighter) -> void:
	for k in FIELDS:
		to.set(k, from.get(k))
