class_name Bot
extends RefCounted
## Computer player. Produces the same input a human would, with human-like reaction delays.

const NAMES := ["Biscuit", "Tango", "Pepper", "Moose", "Ziggy", "Waffle", "Comet", "Noodle"]

var rng := RandomNumberGenerator.new()
var skill := 0.5            # 0 clumsy .. 1 sharp
var _think_t := 0.0
var _move := Vector2.ZERO
var _aim_wait := 0.0
var _aim := Vector2.ZERO
var _grab_cd := 0.0
var _strikes: Array = []
var _wander_to := Vector3.ZERO
var _goal_t := 0.0
var _stroll_t := 0.0
var _last_pos := Vector3.ZERO
var _stuck := 0
var _want := -1
var _skip := -1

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
	_goal_t -= dt
	_stroll_t -= dt
	_strikes = sim.arena.strikes(sim.time)
	var enemy := _nearest_enemy(sim, f)
	if _think_t <= 0.0:
		_think_t = lerpf(0.28, 0.1, skill) * rng.randf_range(0.7, 1.3)
		_decide(sim, f, enemy)
	var dir := _stay_on_floor(sim, f, _move)
	out.x = dir.x
	out.z = dir.y
	_act(sim, f, enemy, out, dt)
	if f.grounded and dir.length() > 0.3:
		var ahead := f.pos + Vector3(dir.x, 0, dir.y).normalized() * 0.7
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
	if _goal_t <= 0.0 or _flat(_wander_to - f.pos).length() < 1.0:
		_goal_t = rng.randf_range(2.0, 4.0)
		_wander_to = sim.arena.random_spot(rng, 0.8)
	var danger := _danger(sim, f)
	if danger != Vector2.ZERO:
		_move = danger
		return
	if f.held_fighter >= 0:
		_move = sim.arena.nearest_drop(f.pos).dir
		return
	if f.held_item >= 0:
		if enemy:
			var gap := _flat(enemy.pos - f.pos).length()
			_move = sim.arena.path_dir(f.pos, enemy.pos) * (1.0 if gap > 5.0 else 0.4)
		return
	var goal := Vector3.INF
	var best := INF
	for it in sim.items:
		if it.state != Item.REST or it.pos.y > 2.5 or (it.fuse >= 0.0 and it.fuse < 2.0) or sim.arena.unsafe(it.pos.x, it.pos.z, sim.time) or it.id == _skip:
			continue
		var d := _flat(it.pos - f.pos).length()
		if d < best:
			best = d
			goal = it.pos
			_want = it.id
	if enemy and enemy.protect_t <= 0.0 and enemy.nograb_t <= 0.0 and _flat(enemy.pos - f.pos).length() < best * 0.5:
		goal = enemy.pos
	# not getting anywhere: give up on that object for a while and stroll
	if f.pos.distance_to(_last_pos) < 0.25:
		_stuck += 1
		if _stuck > 8:
			_stuck = 0
			_skip = _want
			_stroll_t = 1.5
	else:
		_stuck = 0
	_last_pos = f.pos
	if goal == Vector3.INF or _stroll_t > 0.0:
		goal = _wander_to
	_move = sim.arena.path_dir(f.pos, goal) if _flat(goal - f.pos).length() > 0.3 else Vector2.ZERO

## Direction away from a lit bomb about to blow.
func _danger(sim: MatchSim, f: Fighter) -> Vector2:
	for it in sim.items:
		if it.fuse < 0.0 or it.fuse > 1.8 or it.holder == f.id:
			continue
		var d := _flat(f.pos - it.pos)
		if d.length() < Tuning.BOMB_BLAST + 0.8:
			return d.normalized() if d.length() > 0.1 else Vector2.RIGHT
	return Vector2.ZERO

## Turns away from holes, lava, live spikes, lightning marks and crumbling floor.
func _stay_on_floor(sim: MatchSim, f: Fighter, dir: Vector2) -> Vector2:
	if dir.length() < 0.05 and not _bad(sim, _flat(f.pos)):
		return dir
	var want := dir if dir.length() > 0.05 else Vector2.RIGHT
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6, PI]:
		var v := want.rotated(a)
		var at := _flat(f.pos) + _flat(f.vel) * 0.22
		if not _bad(sim, at + v.normalized() * 0.7) and not _bad(sim, at + v.normalized() * 1.3):
			return v
	var home := sim.arena.path_dir(f.pos, Vector3(_wander_to.x, 0, _wander_to.z))
	return home if home != Vector2.ZERO else -_flat(f.vel).normalized()

func _bad(sim: MatchSim, p: Vector2) -> bool:
	if sim.arena.unsafe(p.x, p.y, sim.time):
		return true
	if sim.arena.warn_ring >= 0 and sim.arena.ring_at(sim.arena.tile_of(p.x, p.y)) <= sim.arena.warn_ring:
		return true
	return _strikes.any(func(s): return _flat(s.p).distance_to(p) < Tuning.BOLT_REACH + 0.7)

func _act(sim: MatchSim, f: Fighter, enemy: Fighter, out: Dictionary, dt: float) -> void:
	if f.act == Fighter.WINDUP and f.held_fighter >= 0:
		var away: Vector2 = sim.arena.nearest_drop(f.pos).dir
		out.x = away.x
		out.z = away.y
	elif f.act == Fighter.WINDUP and enemy and f.held_item >= 0:
		out.x = _aim.x          # keep turning onto the target during the wind-up
		out.z = _aim.y
	if not f.can_act() or f.act != Fighter.IDLE or _grab_cd > 0.0:
		return
	if f.held_fighter >= 0:
		var drop := sim.arena.nearest_drop(f.pos)
		var dir: Vector2 = drop.dir
		if drop.dist < 3.5 or sim.fighter(f.held_fighter).escape < 0.35:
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
		var hot := it.fuse >= 0.0 and it.fuse < 1.3
		var reach := 9.0 if it.kind in [Item.STONE, Item.ROCKET] else 6.0
		if hot or (to.length() < reach and _aim_wait > lerpf(1.3, 0.35, skill)):
			# lead the target, with an aiming error that shrinks with skill
			var lead: Vector2 = to + _flat(enemy.vel) * to.length() / Tuning.ITEM_SPEED[it.kind] * skill
			lead = lead.rotated(rng.randfn(0.0, lerpf(0.42, 0.06, skill)))
			var n: Vector2 = lead.normalized()
			out.x = n.x
			out.z = n.y
			_aim = n
			_aim_wait = 0.0
			_press(out)
		return
	_aim_wait = 0.0
	if enemy and enemy.protect_t <= 0.0 and enemy.nograb_t <= 0.0 \
			and sim._reach(f, enemy.pos, sim.fighter_reach(f)) < INF and rng.randf() < (0.4 + 1.6 * skill) * dt:
		_press(out)
		return
	for it in sim.items:
		if it.state == Item.REST and not (it.fuse >= 0.0 and it.fuse < 2.0) \
				and sim._reach(f, it.pos, Tuning.GRAB_REACH_ITEM * 0.9) < INF:
			_press(out)
			return

func _press(out: Dictionary) -> void:
	out.grab = true
	_grab_cd = lerpf(0.9, 0.3, skill)

func _use_power(sim: MatchSim, f: Fighter, enemy: Fighter, out: Dictionary, dt: float) -> void:
	if f.cool_t > 0.0 or f.armed or not f.can_act() or f.act != Fighter.IDLE or out.grab:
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
			if d.length() < 5.0 and _flat(it.vel).normalized().dot(d.normalized()) > 0.9:
				return true
	return false
