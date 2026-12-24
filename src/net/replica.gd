class_name Replica
extends RefCounted
## Client side: plays the host's snapshots back about 100 ms late, blending between them,
## so other players and objects move smoothly despite jitter and loss.

const DELAY := 6.0              # ticks
var render_tick := -1.0
var latest := {}
var _buffer: Array = []

func add(s: Dictionary) -> bool:
	if s.is_empty() or (not latest.is_empty() and s.tick <= latest.tick):
		return false
	latest = s
	_buffer.append(s)
	if _buffer.size() > 40:
		_buffer.pop_front()
	if render_tick < 0.0:
		render_tick = s.tick - DELAY
	return true

func advance(sim: MatchSim, my_id: int) -> void:
	if latest.is_empty():
		return
	render_tick += 1.0
	var off: float = latest.tick - DELAY - render_tick
	if absf(off) > 20.0:
		render_tick += off
	else:
		render_tick += clampf(off * 0.05, -0.3, 0.3)
	while _buffer.size() > 2 and _buffer[1].tick <= render_tick:
		_buffer.pop_front()
	var a: Dictionary = _buffer[0]
	var b: Dictionary = _buffer[1] if _buffer.size() > 1 else a
	var t := clampf((render_tick - a.tick) / maxf(1.0, b.tick - a.tick), 0.0, 1.0)
	sim.time = latest.time
	sim.countdown = latest.countdown
	sim.over = latest.over
	sim.winner = latest.winner
	sim.arena.rings_gone = latest.rings
	sim.arena.warn_ring = latest.warn
	for i in mini(sim.fighters.size(), a.fighters.size()):
		if i == my_id:
			continue
		var f := sim.fighters[i]
		var fa: Fighter = a.fighters[i]
		var fb: Fighter = b.fighters[i]
		Predictor.copy(f, fa if t < 0.5 else fb)
		f.pos = fb.pos if fa.pos.distance_to(fb.pos) > 3.0 else fa.pos.lerp(fb.pos, t)
		f.facing = lerp_angle(fa.facing, fb.facing, t)
	_items(sim, a, b, t)

func _items(sim: MatchSim, a: Dictionary, b: Dictionary, t: float) -> void:
	var known := {}
	for it in sim.items:
		known[it.id] = it
	var next := {}
	for it in b.items:
		next[it.id] = it
	var out: Array[Item] = []
	for ia in a.items:
		var it: Item = known.get(ia.id, null)
		if it == null:
			it = Item.new()
			it.id = ia.id
			it.kind = ia.kind
		var ib: Item = next.get(ia.id, ia)
		var near: Item = ia if t < 0.5 else ib
		for k in ["state", "vel", "holder", "mod", "fuse"]:
			it.set(k, near.get(k))
		it.pos = ib.pos if ia.pos.distance_to(ib.pos) > 3.0 else ia.pos.lerp(ib.pos, t)
		out.append(it)
	sim.items = out
