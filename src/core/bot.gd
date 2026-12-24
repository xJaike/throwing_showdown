class_name Bot
extends RefCounted
## Computer player. Produces the same input a human would, with human-like reaction delays.

const NAMES := ["Biscuit", "Tango", "Pepper", "Moose", "Ziggy", "Waffle", "Comet", "Noodle"]

var rng := RandomNumberGenerator.new()
var skill := 0.5            # 0 clumsy .. 1 sharp
var _think_t := 0.0
var _move := Vector2.ZERO
var _aim_wait := 0.0
var _wander := Vector2.ZERO
var _grab_cd := 0.0

func _init(seed_value := 1, skill_value := 0.5) -> void:
	rng.seed = seed_value
	skill = skill_value

func think(sim: MatchSim, f: Fighter, dt: float) -> Dictionary:
	var out := {"x": 0.0, "z": 0.0, "grab": false, "jump": false, "power": false}
	if not f.active() or sim.countdown > 0.0 or sim.over:
		return out
	if f.held_by >= 0:
		out.jump = rng.randf() < (3.0 + 5.0 * skill) * dt
		return out
	_grab_cd -= dt
	_think_t -= dt
	var enemy := _nearest_enemy(sim, f)
	if _think_t <= 0.0:
		_think_t = lerpf(0.28, 0.1, skill) * rng.randf_range(0.7, 1.3)
		_decide(sim, f, enemy)
	var dir := _stay_on_floor(sim, f, _move)
	out.x = dir.x
	out.z = dir.y
	_act(sim, f, enemy, out, dt)
	if f.grounded and dir.length() > 0.3:
		var ahead := f.pos + Vector3(dir.x, 0, dir.y).normalized() * 0.9
		if sim.arena.push_out(ahead, Tuning.RADIUS) != Vector3.ZERO:
			out.jump = true
	_use_power(sim, f, enemy, out, dt)
	if f.grounded and _incoming(sim, f) and rng.randf() < skill * 5.0 * dt:
		out.jump = true
	return out

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _nearest_enemy(sim: MatchSim, f: Fighter) -> Fighter:
	var best: Fighter = null
	var bd := INF
	for o in sim.fighters:
		if o == f or not o.active() or o.held_by >= 0:
			continue
		var d := f.pos.distance_to(o.pos) + (6.0 if o.protect_t > 0.0 else 0.0)
		if d < bd:
			bd = d
			best = o
	return best

func _decide(sim: MatchSim, f: Fighter, enemy: Fighter) -> void:
	if rng.randf() < 0.15:
		_wander = Vector2.from_angle(rng.randf() * TAU) * 0.5
	var danger := _danger(sim, f)
	if danger != Vector2.ZERO:
		_move = danger
		return
	if f.held_fighter >= 0:
		_move = _edge_dir(sim, f)
		return
	if f.held_item >= 0:
		if enemy:
			var to := _flat(enemy.pos - f.pos)
			_move = to.normalized() if to.length() > 5.0 else (to.normalized() * 0.4 + _wander)
		return
	var goal := Vector2.ZERO
	var best := INF
	for it in sim.items:
		if it.state != Item.REST or it.pos.y > 2.5 or (it.fuse >= 0.0 and it.fuse < 1.4):
			continue
		var d := _flat(it.pos - f.pos).length()
		if d < best:
			best = d
			goal = _flat(it.pos - f.pos)
	if enemy and enemy.protect_t <= 0.0 and enemy.nograb_t <= 0.0:
		var e := _flat(enemy.pos - f.pos)
		if e.length() < best * 0.5:
			goal = e
	_move = goal.normalized() if goal.length() > 0.2 else _wander

## Direction away from a lit bomb about to blow.
func _danger(sim: MatchSim, f: Fighter) -> Vector2:
	for it in sim.items:
		if it.fuse < 0.0 or it.fuse > 1.6 or it.holder == f.id:
			continue
		var d := _flat(f.pos - it.pos)
		if d.length() < Tuning.BOMB_BLAST + 0.8:
			return d.normalized() if d.length() > 0.1 else Vector2.RIGHT
	return Vector2.ZERO

func _edge_dir(sim: MatchSim, f: Fighter) -> Vector2:
	var h := sim.arena.half()
	if h.x - absf(f.pos.x) < h.y - absf(f.pos.z):
		return Vector2(1.0 if f.pos.x >= 0.0 else -1.0, 0)
	return Vector2(0, 1.0 if f.pos.z >= 0.0 else -1.0)

func _stay_on_floor(sim: MatchSim, f: Fighter, dir: Vector2) -> Vector2:
	var h := sim.arena.half()
	if sim.arena.warn_ring >= 0:
		h -= Vector2.ONE * Arena.TILE
	var margin := 1.0
	var look := _flat(f.pos) + _flat(f.vel) * 0.25 + dir * 0.4
	if absf(look.x) > h.x - margin:
		dir.x = -signf(look.x)
	if absf(look.y) > h.y - margin:
		dir.y = -signf(look.y)
	return dir.limit_length(1.0)

func _act(sim: MatchSim, f: Fighter, enemy: Fighter, out: Dictionary, dt: float) -> void:
	if not f.can_act() or _grab_cd > 0.0:
		return
	if f.held_fighter >= 0:
		var dir := _edge_dir(sim, f)
		var h := sim.arena.half()
		var edge := minf(h.x - absf(f.pos.x), h.y - absf(f.pos.z))
		if edge < 3.0 or sim.fighter(f.held_fighter).escape < 0.25:
			out.x = dir.x
			out.z = dir.y
			_press(out)
		return
	if f.held_item >= 0:
		var it := sim.item(f.held_item)
		if enemy == null or it == null:
			return
		_aim_wait += dt
		var to := _flat(enemy.pos - f.pos)
		var hot := it.fuse >= 0.0 and it.fuse < 1.0
		var reach := 11.0 if it.kind in [Item.STONE, Item.ROCKET] else 7.5
		if hot or (to.length() < reach and _aim_wait > lerpf(1.3, 0.35, skill)):
			# lead the target, with an aiming error that shrinks with skill
			var lead: Vector2 = to + _flat(enemy.vel) * to.length() / Tuning.ITEM_SPEED[it.kind] * skill
			lead = lead.rotated(rng.randfn(0.0, lerpf(0.42, 0.06, skill)))
			var n: Vector2 = lead.normalized()
			out.x = n.x
			out.z = n.y
			_aim_wait = 0.0
			_press(out)
		return
	_aim_wait = 0.0
	if enemy and enemy.protect_t <= 0.0 and enemy.nograb_t <= 0.0 \
			and sim._reach(f, enemy.pos, sim.fighter_reach(f)) < INF and rng.randf() < (0.4 + 1.6 * skill) * dt:
		_press(out)
		return
	for it in sim.items:
		if it.state == Item.REST and not (it.fuse >= 0.0 and it.fuse < 1.4) \
				and sim._reach(f, it.pos, Tuning.GRAB_REACH_ITEM * 0.9) < INF:
			_press(out)
			return

func _press(out: Dictionary) -> void:
	out.grab = true
	_grab_cd = lerpf(0.9, 0.3, skill)

func _use_power(sim: MatchSim, f: Fighter, enemy: Fighter, out: Dictionary, dt: float) -> void:
	if f.cool_t > 0.0 or f.armed or not f.can_act() or out.grab:
		return
	var eager := (1.0 + 4.0 * skill) * dt
	match f.power:
		Powers.CATCH, Powers.SHIELD:
			if _incoming(sim, f) and rng.randf() < eager * 3.0:
				out.power = true
		Powers.QUAKE:
			if enemy and enemy.grounded and f.pos.distance_to(enemy.pos) < Tuning.QUAKE_REACH * 0.8 and rng.randf() < eager:
				out.power = true
		Powers.BLINK:
			if rng.randf() < eager and (_incoming(sim, f) or (enemy and f.held_item < 0 and f.pos.distance_to(enemy.pos) > 4.0)):
				out.power = true
		_:
			if f.power in Powers.THROWS and (f.held_item >= 0 or (f.held_fighter >= 0 and f.power != Powers.SPLIT)) and rng.randf() < eager * 2.0:
				out.power = true

func _incoming(sim: MatchSim, f: Fighter) -> bool:
	for it in sim.items:
		if it.state == Item.FLYING and it.thrower != f.id:
			var d := _flat(f.pos - it.pos)
			if d.length() < 4.5 and _flat(it.vel).normalized().dot(d.normalized()) > 0.9:
				return true
	return false
