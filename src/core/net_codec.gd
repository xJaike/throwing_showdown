class_name NetCodec
## Binary network messages. Pure functions; anything malformed decodes to an empty result.

const VERSION := 2
const POS := 256.0          # position and velocity steps per metre
const MAX_PACKET := 1200
const INPUT_COPIES := 4     # each input packet repeats the last few inputs

# ------------------------------------------------------------------ snapshots

static func _v3(b: StreamPeerBuffer, v: Vector3) -> void:
	for i in 3:
		b.put_16(int(clampf(roundf(v[i] * POS), -32767, 32767)))

static func _get_v3(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_16(), b.get_16(), b.get_16()) / POS

static func _t(b: StreamPeerBuffer, seconds: float, steps := 60.0) -> void:
	b.put_u8(int(clampf(ceilf(seconds * steps - 0.01), 0, 255)))

static func pack(sim: MatchSim, tick: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(tick)
	b.put_float(sim.time)
	b.put_float(sim.countdown)
	b.put_u8(sim.arena.rings_gone)
	b.put_8(sim.arena.warn_ring)
	b.put_u8(1 if sim.over else 0)
	b.put_8(sim.winner)
	b.put_u8(sim.fighters.size())
	for f in sim.fighters:
		_v3(b, f.pos)
		_v3(b, f.vel)
		b.put_u16(int(fposmod(f.facing, TAU) / TAU * 65535.0))
		b.put_u16(int(roundf(f.lp * 100.0)))
		b.put_u8(int(f.grounded) | int(f.out) << 1 | int(f.thrown) << 2 | int(f.armed) << 3)
		b.put_u16(f.held_item + 1)
		b.put_8(f.held_fighter)
		b.put_8(f.held_by)
		b.put_8(f.thrown_by)
		b.put_8(f.throw_mod)
		b.put_u8(int(clampf(f.escape, 0, 1) * 255.0))
		b.put_u8(f.kos)
		for t in [f.stun_t, f.protect_t, f.nograb_t, f.mercy_t, f.respawn_t, f.catch_t, f.shield_t, f.slow_t]:
			_t(b, t)
		_t(b, f.cool_t, 20.0)
		b.put_u8(f.act)
		_t(b, f.act_t, 100.0)
		_t(b, f.act_len, 100.0)
	b.put_u8(sim.items.size())
	for it in sim.items:
		b.put_u16(it.id & 0xffff)
		b.put_u8(it.kind | it.state << 3)
		_v3(b, it.pos)
		_v3(b, it.vel)
		b.put_8(it.holder)
		b.put_8(it.mod)
		b.put_8(int(clampf(it.fuse * 40.0, -1, 127)))
	return b.data_array

const HEAD_BYTES := 17
const FIGHTER_BYTES := 37
const ITEM_BYTES := 18

## {tick, time, countdown, rings, warn, over, winner, fighters: [Fighter], items: [Item]} or {}.
static func unpack(data: PackedByteArray) -> Dictionary:
	if data.size() < HEAD_BYTES + 1 or data.size() > 4096:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var s := {"tick": b.get_u32(), "time": b.get_float(), "countdown": b.get_float(), "rings": b.get_u8(),
		"warn": b.get_8(), "over": b.get_u8() == 1, "winner": b.get_8(), "fighters": [], "items": []}
	var n := b.get_u8()
	if n > Tuning.MAX_PLAYERS or data.size() < HEAD_BYTES + n * FIGHTER_BYTES + 1 or not is_finite(s.time) or not is_finite(s.countdown):
		return {}
	for i in n:
		var f := Fighter.new()
		f.id = i
		f.pos = _get_v3(b)
		f.vel = _get_v3(b)
		f.facing = b.get_u16() / 65535.0 * TAU
		f.lp = b.get_u16() / 100.0
		var flags := b.get_u8()
		f.grounded = flags & 1 != 0
		f.out = flags & 2 != 0
		f.thrown = flags & 4 != 0
		f.armed = flags & 8 != 0
		f.held_item = b.get_u16() - 1
		f.held_fighter = clampi(b.get_8(), -1, n - 1)
		f.held_by = clampi(b.get_8(), -1, n - 1)
		f.thrown_by = clampi(b.get_8(), -1, n - 1)
		f.throw_mod = clampi(b.get_8(), -1, Powers.COUNT - 1)
		f.escape = b.get_u8() / 255.0
		f.kos = b.get_u8()
		for k in ["stun_t", "protect_t", "nograb_t", "mercy_t", "respawn_t", "catch_t", "shield_t", "slow_t"]:
			f.set(k, b.get_u8() / 60.0)
		f.cool_t = b.get_u8() / 20.0
		f.act = clampi(b.get_u8(), 0, Fighter.MISS)
		f.act_t = b.get_u8() / 100.0
		f.act_len = maxf(b.get_u8() / 100.0, 0.01)
		s.fighters.append(f)
	var m := b.get_u8()
	if data.size() != HEAD_BYTES + n * FIGHTER_BYTES + 1 + m * ITEM_BYTES:
		return {}
	for i in m:
		var it := Item.new()
		it.id = b.get_u16()
		var ks := b.get_u8()
		it.kind = ks & 7
		it.state = ks >> 3
		if it.kind >= Item.KINDS or it.state > Item.FLYING:
			return {}
		it.pos = _get_v3(b)
		it.vel = _get_v3(b)
		it.holder = clampi(b.get_8(), -1, n - 1)
		it.mod = clampi(b.get_8(), -1, Powers.COUNT - 1)
		var fuse := b.get_8()
		it.fuse = fuse / 40.0 if fuse >= 0 else -1.0
		s.items.append(it)
	return s

# ------------------------------------------------------------------ inputs

## The stick as the host will see it; clients must predict with exactly this.
static func quantize(input: Dictionary) -> Dictionary:
	var v := Fighter.clean_stick(input)
	var out := input.duplicate()
	out.x = roundf(v.x * 127.0) / 127.0
	out.z = roundf(v.y * 127.0) / 127.0
	return out

## frames: [{seq, x, z, c: [grab, jump, power counters]}], consecutive, oldest first.
static func pack_inputs(frames: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var last := frames.slice(-INPUT_COPIES)
	b.put_u32(last[-1].seq)
	b.put_u8(last.size())
	for f in last:
		b.put_8(int(roundf(f.x * 127.0)))
		b.put_8(int(roundf(f.z * 127.0)))
		for c in f.c:
			b.put_u8(c & 255)
	return b.data_array

static func unpack_inputs(data: PackedByteArray) -> Array:
	if data.size() < 10 or data.size() > 5 + INPUT_COPIES * 5:
		return []
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var seq := b.get_u32()
	var n := b.get_u8()
	if n < 1 or data.size() != 5 + n * 5:
		return []
	var out := []
	for i in n:
		var x := b.get_8() / 127.0
		var z := b.get_8() / 127.0
		out.append({"seq": seq - n + 1 + i, "x": x, "z": z, "c": [b.get_u8(), b.get_u8(), b.get_u8()]})
	return out
