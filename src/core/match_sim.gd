class_name MatchSim
extends RefCounted
## The whole match: rules, fighters and objects. No nodes, no engine physics.
## step() takes {fighter id: input} and returns the events of that tick for effects,
## sound and network. Inputs: {x, z, grab, jump, power}; buttons are "pressed this tick".

var arena: Arena
var fighters: Array[Fighter] = []
var items: Array[Item] = []
var rng := RandomNumberGenerator.new()
var time := 0.0
var countdown := 0.0
var over := false
var winner := -1            # fighter id, or -1 for a draw
var spawning := true
var _next_item := 1
var _spawn_t := 0.0
var _events: Array = []

static func create(roster: Array, seed_value: int, stage := Stages.YARD) -> MatchSim:
	var s := MatchSim.new()
	s.arena = Arena.new(stage, seed_value)
	s.rng.seed = seed_value
	s.countdown = Tuning.COUNTDOWN
	for i in roster.size():
		var f := Fighter.new()
		f.id = i
		f.name = roster[i].get("name", "Player")
		f.color = int(roster[i].get("color", i))
		f.look = Look.clean(roster[i].get("look", []))
		f.power = clampi(int(roster[i].get("power", Powers.NONE)), -1, Powers.COUNT - 1)
		f.is_bot = roster[i].get("is_bot", false)
		f.pos = s.arena.start_pos(i, roster.size())
		f.facing = Vector2(-f.pos.x, -f.pos.z).angle()
		s.fighters.append(f)
	for i in s._stock_target():
		s.spawn_item(s._random_kind(), s.arena.random_spot(s.rng))
	return s

## Empty arena with no countdown or object spawning (tests).
static func bare(n: int, stage := Stages.YARD) -> MatchSim:
	var roster := []
	for i in n:
		roster.append({"name": "P%d" % (i + 1)})
	var s := create(roster, 1, stage)
	s.items.clear()
	s.spawning = false
	s.countdown = 0.0
	return s

func item(id: int) -> Item:
	for it in items:
		if it.id == id:
			return it
	return null

func fighter(id: int) -> Fighter:
	return fighters[id] if id >= 0 and id < fighters.size() else null

func alive_count() -> int:
	return fighters.filter(func(f): return not f.out).size()

func emit(type: String, data := {}) -> void:
	data["e"] = type
	_events.append(data)

# ------------------------------------------------------------------ tick

func step(inputs: Dictionary, dt: float) -> Array:
	if countdown > 0.0:
		countdown -= dt
		if countdown <= 0.0:
			emit("go")
	else:
		if not over:
			time += dt
			_step_sudden_death()
			_step_storm(dt)
			_step_spawns(dt)
		for f in fighters:
			_step_fighter(f, inputs.get(f.id, {}), dt)
		_separate()
		_carry()
		for it in items.duplicate():
			_step_item(it, dt)
		items = items.filter(func(i): return not i.gone)
		if not over and fighters.size() > 1 and alive_count() <= 1:
			over = true
			for f in fighters:
				if not f.out:
					winner = f.id
			emit("over", {"winner": winner})
	var out := _events
	_events = []
	return out

func _step_sudden_death() -> void:
	var t := time - Tuning.SUDDEN_DEATH_AT
	if t < 0.0 or arena.rings_gone >= arena.rings:
		return
	var due := arena.rings_gone * Tuning.RING_EVERY
	if t >= due + Tuning.RING_WARN:
		arena.rings_gone += 1
		arena.warn_ring = -1
		emit("ring", {"n": arena.rings_gone})
	elif t >= due and arena.warn_ring < 0:
		arena.warn_ring = arena.rings_gone
		emit("warn_ring", {"n": arena.warn_ring})

# ------------------------------------------------------------------ fighters

func _step_fighter(f: Fighter, input: Dictionary, dt: float) -> void:
	if f.out:
		return
	if f.respawn_t > 0.0:
		f.respawn_t -= dt
		if f.respawn_t <= 0.0:
			_respawn(f)
		return
	var doing := f.act
	f.tick_timers(dt)
	if f.held_by >= 0:
		_struggle(f, input, dt)
		return
	if doing != Fighter.IDLE and f.act == Fighter.IDLE:
		_finish(f, doing)
	var free := f.can_act() and f.act == Fighter.IDLE
	if free and input.get("power", false):
		_use_power(f, input)
	if free and f.act == Fighter.IDLE and input.get("grab", false):
		if f.held_item >= 0 or f.held_fighter >= 0:
			var stick := Fighter.clean_stick(input)
			if stick.length() > 0.15:
				f.facing = stick.angle()
			var it := item(f.held_item)
			f.start(Fighter.WINDUP, Tuning.WINDUP_ITEM[it.kind] if it else Tuning.WINDUP_FIGHTER)
			f.protect_t = 0.0
			emit("windup", {"id": f.id})
		else:
			_reach_out(f)
	f.carry_mul = _carry_mul(f)
	var touched := f.move(input, arena, dt)
	if f.thrown:
		_step_thrown(f, touched)
	_step_ground(f)
	if f.pos.y < Tuning.FALL_Y:
		_fell(f)

func _carry_mul(f: Fighter) -> float:
	if f.held_fighter >= 0:
		return Tuning.CARRY_FIGHTER_SPEED
	var it := item(f.held_item)
	return Tuning.ITEM_CARRY[it.kind] if it else 1.0

func _struggle(f: Fighter, input: Dictionary, dt: float) -> void:
	var h := fighter(f.held_by)
	var hold := Tuning.GRIP_HOLD if h.power == Powers.GRIP else 1.0
	if h.act != Fighter.LIFT:
		f.escape -= dt / (Tuning.ESCAPE_TIME * hold)
	for b in ["grab", "jump", "power"]:
		if input.get(b, false):
			f.escape -= Tuning.MASH_VALUE / hold
			break
	if f.escape <= 0.0:
		_release(h)
		f.vel = -h.forward() * 4.0 + Vector3(0, 5, 0)
		h.stun_t = maxf(h.stun_t, 0.3)
		emit("escape", {"id": f.id})

## Pressing grab starts a reach; what is in front when it ends gets taken.
func _reach_out(f: Fighter) -> void:
	f.protect_t = 0.0
	var t := _target(f)
	f.start(Fighter.REACH, Tuning.REACH_FIGHTER if t is Fighter else Tuning.REACH_ITEM)
	emit("reach", {"id": f.id})

func _finish(f: Fighter, doing: int) -> void:
	if not f.can_act():
		return
	if doing == Fighter.REACH:
		_take(f, _target(f))
	elif doing == Fighter.WINDUP and (f.held_item >= 0 or f.held_fighter >= 0):
		_throw(f)

## Floor hazards under a fighter's feet.
func _step_ground(f: Fighter) -> void:
	if f.out or f.thrown or not f.grounded or f.pos.y > 0.3:
		return
	match arena.zone(f.pos.x, f.pos.z):
		"L":
			if damage(f, Tuning.LAVA_DAMAGE, _blame(f), Vector3(0, 5.5, 0), 0.0):
				emit("burn", {"p": f.pos})
		"S", "T":
			if Arena.spike_state(arena.zone(f.pos.x, f.pos.z), time) == 2:
				damage(f, Tuning.SPIKE_DAMAGE, _blame(f), Vector3(0, 6.0, 0))

## Whoever sent you into a hazard gets the credit.
func _blame(f: Fighter) -> int:
	return f.last_hit_by if f.last_hit_t > 0.0 else -1

func _step_storm(dt: float) -> void:
	if not arena.storm or time < Tuning.STORM_FIRST:
		return
	var k := int(floorf((time - Tuning.STORM_FIRST) / Tuning.STORM_EVERY))
	if Arena.wave_time(k) > time - dt:
		for p in arena.wave_spots(k):
			emit("bolt", {"p": p})
			blast(p, Tuning.BOLT_REACH, Tuning.BOLT_DAMAGE, -1)

## Nearest thing in reach: an Item, a Fighter or null.
func _target(f: Fighter) -> RefCounted:
	var best := INF
	var target_item: Item = null
	var target: Fighter = null
	for it in items:
		if it.state != Item.REST:
			continue
		var d := _reach(f, it.pos, Tuning.GRAB_REACH_ITEM + it.radius())
		if d < best:
			best = d
			target_item = it
	for o in fighters:
		if o == f or not o.active() or o.held_by >= 0 or o.thrown or o.protect_t > 0.0 or o.nograb_t > 0.0 or o.shield_t > 0.0:
			continue
		var d := _reach(f, o.pos, fighter_reach(f))
		if d < best:
			best = d
			target = o
	return target if target else target_item

func _take(f: Fighter, t: RefCounted) -> void:
	if t is Fighter:
		var target: Fighter = t
		_drop_all(target)
		target.held_by = f.id
		target.escape = 1.0
		target.vel = Vector3.ZERO
		f.held_fighter = target.id
		f.start(Fighter.LIFT, Tuning.LIFT_FIGHTER)
		_credit(target, f.id)
		emit("grab_fighter", {"id": f.id, "target": target.id})
	elif t is Item:
		var it: Item = t
		it.state = Item.HELD
		it.holder = f.id
		it.thrower = -1
		f.held_item = it.id
		f.start(Fighter.LIFT, Tuning.LIFT_ITEM[it.kind])
		if it.kind == Item.BOMB and it.fuse < 0.0:
			it.fuse = Tuning.BOMB_FUSE
		emit("pickup", {"id": f.id, "item": it.id})
	else:
		f.start(Fighter.MISS, Tuning.MISS_TIME)
		emit("miss", {"id": f.id})

func fighter_reach(f: Fighter) -> float:
	return Tuning.GRAB_REACH_FIGHTER * (Tuning.GRIP_REACH if f.power == Powers.GRIP else 1.0)

## Distance to a grab target, or INF when out of reach or behind.
func _reach(f: Fighter, p: Vector3, reach: float) -> float:
	var d := Vector3(p.x - f.pos.x, 0, p.z - f.pos.z)
	var dist := d.length()
	if dist > reach or absf(p.y - f.pos.y) > 1.4:
		return INF
	if dist > 0.7 and d.normalized().dot(f.forward()) < Tuning.GRAB_CONE:
		return INF
	return dist

func _throw(f: Fighter) -> void:
	f.protect_t = 0.0
	var dir := _aim(f)
	f.facing = Vector2(dir.x, dir.z).angle()
	var mod := _spend_armed(f)
	var boost := Tuning.POWER_MULT if mod == Powers.POWER else 1.0
	if f.held_fighter >= 0:
		var t := fighter(f.held_fighter)
		_release(f)
		t.thrown = true
		t.thrown_by = f.id
		t.mercy_t = 0.0
		t.throw_mod = mod
		t.pos = f.pos + Vector3(0, 1.0, 0) + dir * 0.6
		t.vel = dir * Tuning.THROW_FIGHTER_SPEED * boost + Vector3(0, Tuning.THROW_FIGHTER_UP, 0)
		_credit(t, f.id)
		emit("throw", {"id": f.id, "target": t.id})
		if mod == Powers.POWER:
			_recoil(f, dir, t.id)
		return
	var it := item(f.held_item)
	f.held_item = -1
	if it == null:
		return
	it.holder = -1
	it.thrower = f.id
	launch(it, f.pos + Vector3(0, 1.2, 0) + dir * 0.6, dir * Tuning.ITEM_SPEED[it.kind] * boost + Vector3(0, Tuning.ITEM_UP[it.kind], 0))
	it.mod = mod
	it.power = boost
	emit("throw", {"id": f.id, "item": it.id})
	match mod:
		Powers.HOMING:
			it.target = _homing_target(f, dir)
		Powers.POWER:
			_recoil(f, dir, -1)
		Powers.SPLIT:
			it.power = Tuning.SPLIT_SHARE
			for side in [-1.0, 1.0]:
				if items.size() >= Tuning.MAX_ITEMS:
					break
				var c := spawn_item(it.kind, it.pos)
				c.thrower = f.id
				launch(c, it.pos, it.vel.rotated(Vector3.UP, Tuning.SPLIT_ANGLE * side))
				c.power = it.power
				c.fuse = it.fuse
				c.copy = true

# ------------------------------------------------------------------ powers

func _use_power(f: Fighter, input: Dictionary) -> void:
	if f.cool_t > 0.0 or f.armed or f.power < 0 or f.power == Powers.GRIP:
		return
	var stick := Fighter.clean_stick(input)
	match f.power:
		Powers.BLINK:
			var ang := stick.angle() if stick.length() > 0.15 else f.facing
			var spot := _blink_spot(f, Vector3(cos(ang), 0, sin(ang)))
			if spot == f.pos:
				return
			emit("blink", {"id": f.id, "from": f.pos, "p": spot})
			f.pos = spot
			f.facing = ang
			f.vel.y = maxf(0.0, f.vel.y)
		Powers.CATCH:
			if f.held_item >= 0 or f.held_fighter >= 0:
				return
			f.catch_t = Tuning.CATCH_TIME
		Powers.SHIELD:
			f.shield_t = Tuning.SHIELD_TIME
		Powers.QUAKE:
			if not f.grounded:
				return
			_quake(f)
		_:
			f.armed = true
			emit("power", {"id": f.id})
			return
	f.cool_t = Powers.INFO[f.power].cd
	emit("power", {"id": f.id})

## Consumes an armed throw power and starts its cooldown. Players cannot be split.
func _spend_armed(f: Fighter) -> int:
	if not f.armed or (f.power == Powers.SPLIT and f.held_fighter >= 0):
		return Powers.NONE
	f.armed = false
	f.cool_t = Powers.INFO[f.power].cd
	return f.power

func _blink_spot(f: Fighter, dir: Vector3) -> Vector3:
	var d := Tuning.BLINK_DIST
	while d >= 0.5:
		var p := f.pos + dir * d
		var solid := p.y > -0.6
		for o in [Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
			solid = solid and arena.has_floor(p.x + o.x, p.z + o.y)
		if solid:
			p.y = maxf(p.y, 0.0)
			if arena.push_out(p, Tuning.RADIUS) == Vector3.ZERO:
				return p
		d -= 0.25
	return f.pos

func _shovable(o: Fighter) -> bool:
	return o.active() and o.held_by < 0 and o.protect_t <= 0.0 and o.shield_t <= 0.0

func _recoil(f: Fighter, dir: Vector3, thrown_id: int) -> void:
	f.vel = -dir * Tuning.RECOIL + Vector3(0, 2.5, 0)
	f.grounded = false
	f.stun_t = maxf(f.stun_t, 0.3)
	for o in fighters:
		if o == f or o.id == thrown_id or not _shovable(o):
			continue
		var d := Vector3(o.pos.x - f.pos.x, 0, o.pos.z - f.pos.z)
		if d.length() > Tuning.RECOIL_REACH or absf(o.pos.y - f.pos.y) > 2.0:
			continue
		o.vel = d.normalized() * Tuning.RECOIL + Vector3(0, 2.5, 0)
		o.grounded = false
		o.stun_t = maxf(o.stun_t, 0.3)
		_credit(o, f.id)
	emit("recoil", {"id": f.id, "p": f.pos})

func _quake(f: Fighter) -> void:
	for o in fighters:
		if o == f or not o.grounded or not _shovable(o):
			continue
		var d := Vector3(o.pos.x - f.pos.x, 0, o.pos.z - f.pos.z)
		if d.length() > Tuning.QUAKE_REACH or absf(o.pos.y - f.pos.y) > 1.5:
			continue
		_drop_all(o)
		o.vel = d.normalized() * 2.5 + Vector3(0, 4, 0)
		o.grounded = false
		o.stun_t = maxf(o.stun_t, Tuning.QUAKE_STUN)
		_credit(o, f.id)
	emit("quake", {"id": f.id, "p": f.pos})

func _homing_target(f: Fighter, dir: Vector3) -> int:
	var best := INF
	var id := -1
	for o in fighters:
		if o == f or not o.active() or o.held_by >= 0:
			continue
		var d := Vector3(o.pos.x - f.pos.x, 0, o.pos.z - f.pos.z)
		if d.length() < best and dir.angle_to(d) < Tuning.HOMING_CONE:
			best = d.length()
			id = o.id
	return id

## Turns a flat velocity toward a fighter at the homing rate.
func _home(vel: Vector3, p: Vector3, target: int, dt: float) -> Vector3:
	var t := fighter(target)
	if t == null or not t.active():
		return vel
	var flat := Vector2(vel.x, vel.z)
	var want := Vector2(t.pos.x - p.x, t.pos.z - p.z)
	var turn := clampf(angle_difference(flat.angle(), want.angle()), -Tuning.HOMING_TURN * dt, Tuning.HOMING_TURN * dt)
	flat = flat.rotated(turn)
	return Vector3(flat.x, vel.y, flat.y)

func launch(it: Item, from: Vector3, vel: Vector3) -> void:
	it.state = Item.FLYING
	it.pos = from
	it.vel = vel
	it.age = 0.0
	it.power = 1.0
	it.mod = Powers.NONE
	it.target = -1
	it.hit_ids.clear()

## Facing direction, turned a little toward an enemy who is nearly lined up.
func _aim(f: Fighter) -> Vector3:
	var best := Tuning.ASSIST_CONE
	var turn := 0.0
	for o in fighters:
		if o == f or not o.active() or o.id == f.held_fighter:
			continue
		var d := Vector2(o.pos.x - f.pos.x, o.pos.z - f.pos.z)
		if d.length() > Tuning.ASSIST_RANGE or d.length() < 0.1:
			continue
		var a := angle_difference(f.facing, d.angle())
		if absf(a) < best:
			best = absf(a)
			turn = clampf(a, -Tuning.ASSIST_TURN, Tuning.ASSIST_TURN)
	var ang := f.facing + turn
	return Vector3(cos(ang), 0, sin(ang))

## Holder lets go of a captive without throwing.
func _release(h: Fighter) -> void:
	var t := fighter(h.held_fighter)
	h.held_fighter = -1
	if t:
		t.held_by = -1
		t.nograb_t = Tuning.NOGRAB_TIME
		t.grounded = false

func _drop_all(f: Fighter) -> void:
	f.act = Fighter.IDLE
	f.act_t = 0.0
	if f.held_fighter >= 0:
		_release(f)
	var it := item(f.held_item)
	f.held_item = -1
	if it:
		it.holder = -1
		it.state = Item.REST
		it.vel = Vector3(0, 2, 0)

func _step_thrown(f: Fighter, touched: String) -> void:
	var boost := Tuning.POWER_MULT if f.throw_mod == Powers.POWER else 1.0
	if f.throw_mod == Powers.HOMING:
		f.vel = _home(f.vel, f.pos, _homing_target_near(f), Tuning.TICK)
	for o in fighters:
		if o == f or o.id == f.thrown_by or not o.active() or o.held_by >= 0:
			continue
		if Vector2(o.pos.x - f.pos.x, o.pos.z - f.pos.z).length() < Tuning.RADIUS * 2.2 and absf(o.pos.y - f.pos.y) < Tuning.HEIGHT:
			var push := Vector3(f.vel.x, 0, f.vel.z).normalized()
			if o.shield_t > 0.0:
				f.vel = -push * 7.0 + Vector3(0, 4, 0)
				f.thrown_by = o.id
				emit("bounce", {"p": f.pos})
				return
			if damage(o, Tuning.THROWN_DAMAGE * boost, f.thrown_by, push * 5.5) and f.throw_mod == Powers.FREEZE:
				o.slow_t = Tuning.SLOW_TIME
			f.vel = -push * 2.0 + Vector3(0, 2, 0)
			_thrown_impact(f)
			return
	if touched != "":
		_thrown_impact(f)

func _thrown_impact(f: Fighter) -> void:
	f.thrown = false
	f.nograb_t = Tuning.NOGRAB_TIME
	var mod := f.throw_mod
	f.throw_mod = Powers.NONE
	var hurt := damage(f, Tuning.THROWN_DAMAGE * (Tuning.POWER_MULT if mod == Powers.POWER else 1.0), f.thrown_by)
	if hurt and mod == Powers.FREEZE:
		f.slow_t = Tuning.SLOW_TIME
	if mod == Powers.EXPLOSIVE:
		blast(f.pos + Vector3(0, 0.6, 0), Tuning.ROCKET_BLAST, Tuning.ROCKET_BLAST_DAMAGE, f.thrown_by, f.id)

func _homing_target_near(f: Fighter) -> int:
	var best := INF
	var id := -1
	for o in fighters:
		if o == f or o.id == f.thrown_by or not o.active() or o.held_by >= 0:
			continue
		var d := Vector3(o.pos.x - f.pos.x, 0, o.pos.z - f.pos.z)
		if d.length() < best and Vector3(f.vel.x, 0, f.vel.z).angle_to(d) < Tuning.HOMING_CONE:
			best = d.length()
			id = o.id
	return id

func _fell(f: Fighter) -> void:
	_drop_all(f)
	f.thrown = false
	f.lp = maxf(0.0, f.lp - Tuning.FALL_DAMAGE) if not over else f.lp
	emit("fall", {"id": f.id, "p": f.pos})
	if f.lp <= 0.0:
		_knock_out(f, f.last_hit_by if f.last_hit_t > 0.0 else -1)
	else:
		f.respawn_t = Tuning.RESPAWN_TIME

func _respawn(f: Fighter) -> void:
	var best := -1.0
	var spot := Vector3.ZERO
	for i in 6:     # the emptiest of a few central spots
		var p := arena.random_spot(rng, 0.55)
		var near := INF
		for o in fighters:
			if o != f and o.active():
				near = minf(near, p.distance_to(o.pos))
		if near > best:
			best = near
			spot = p
	f.respawn_t = 0.0
	f.pos = spot + Vector3(0, Tuning.RESPAWN_HEIGHT, 0)
	f.vel = Vector3.ZERO
	f.grounded = false
	f.stun_t = 0.0
	f.slow_t = 0.0
	f.throw_mod = Powers.NONE
	f.protect_t = Tuning.PROTECT_TIME
	emit("respawn", {"id": f.id})

func _credit(f: Fighter, by: int) -> void:
	if by >= 0 and by != f.id:
		f.last_hit_by = by
		f.last_hit_t = Tuning.CREDIT_TIME

## All harm except falling goes through here.
func damage(f: Fighter, amount: float, by: int, knock := Vector3.ZERO, stun := Tuning.KNOCKDOWN_TIME) -> bool:
	if over or not f.active() or f.protect_t > 0.0 or f.mercy_t > 0.0 or f.shield_t > 0.0:
		return false
	f.mercy_t = Tuning.MERCY_TIME
	_credit(f, by)
	f.lp = maxf(0.0, f.lp - amount)
	emit("hit", {"id": f.id, "by": by, "dmg": amount, "p": f.pos + Vector3(0, 1, 0)})
	_drop_all(f)
	if f.lp <= 0.0:
		_knock_out(f, by)
		return true
	if f.held_by < 0:
		f.vel += knock
		if knock != Vector3.ZERO:
			f.vel.y = maxf(f.vel.y, 3.0)
			f.grounded = false
		f.stun_t = maxf(f.stun_t, stun)
	return true

func _knock_out(f: Fighter, by: int) -> void:
	_drop_all(f)
	if f.held_by >= 0:
		_release(fighter(f.held_by))
	f.lp = 0.0
	f.out = true
	f.thrown = false
	var k := fighter(by)
	if k and k != f:
		k.kos += 1
	emit("ko", {"id": f.id, "by": by, "p": f.pos})

func remove_player(id: int) -> void:
	var f := fighter(id)
	if f and not f.out:
		_knock_out(f, -1)

func _separate() -> void:
	for i in fighters.size():
		var a := fighters[i]
		if not a.active() or a.held_by >= 0 or a.thrown:
			continue
		for j in range(i + 1, fighters.size()):
			var b := fighters[j]
			if not b.active() or b.held_by >= 0 or b.thrown or absf(a.pos.y - b.pos.y) > Tuning.HEIGHT:
				continue
			var d := Vector3(b.pos.x - a.pos.x, 0, b.pos.z - a.pos.z)
			var gap := Tuning.RADIUS * 2.0 - d.length()
			if gap > 0.0:
				var n := d.normalized() if d.length() > 0.001 else Vector3.RIGHT
				a.pos -= n * gap * 0.25
				b.pos += n * gap * 0.25

func _carry() -> void:
	for f in fighters:
		var t := fighter(f.held_fighter)
		if t:
			t.pos = f.carry_point(Tuning.CARRY_Y)
			t.vel = f.vel
			t.facing = f.facing
			t.grounded = false

# ------------------------------------------------------------------ objects

func _stock_target() -> int:
	return mini(Tuning.MAX_ITEMS, 8 + fighters.size())

func _random_kind() -> int:
	var total := 0
	for w in Tuning.ITEM_WEIGHT:
		total += w
	var r := rng.randi_range(1, total)
	for k in Item.KINDS:
		r -= Tuning.ITEM_WEIGHT[k]
		if r <= 0:
			return k
	return Item.STONE

func spawn_item(kind: int, p: Vector3) -> Item:
	var it := Item.new()
	it.id = _next_item
	_next_item += 1
	it.kind = kind
	it.pos = p
	items.append(it)
	return it

func _step_spawns(dt: float) -> void:
	if not spawning or arena.rings_gone >= arena.rings:
		return
	_spawn_t += dt
	if _spawn_t >= Tuning.ITEM_RESPAWN:
		_spawn_t = 0.0
		if items.size() < _stock_target():
			var it := spawn_item(_random_kind(), arena.random_spot(rng) + Vector3(0, 7, 0))
			emit("spawn", {"item": it.id})

func _step_item(it: Item, dt: float) -> void:
	if it.gone:
		return
	if it.fuse >= 0.0:
		it.fuse -= dt
		if it.fuse < 0.0:
			explode(it)
			return
	if it.state == Item.HELD:
		var h := fighter(it.holder)
		it.pos = h.carry_point(Tuning.CARRY_Y + it.radius())
		it.vel = Vector3.ZERO
		return
	it.age += dt
	var flying := it.state == Item.FLYING
	if flying and it.target >= 0:
		it.vel = _home(it.vel, it.pos, it.target, dt)
	if it.kind == Item.ROCKET and flying:
		if it.age > Tuning.ROCKET_LIFE:
			explode(it)
			return
	else:
		it.vel.y -= Tuning.GRAVITY * dt
	it.pos += it.vel * dt
	if flying and _item_hits_fighter(it):
		return
	var feet := it.pos - Vector3(0, it.radius(), 0)
	var push := arena.push_out(feet, it.radius())
	if push != Vector3.ZERO:
		if flying and (it.kind == Item.ROCKET or it.mod == Powers.EXPLOSIVE):
			explode(it)
			return
		if flying and it.kind == Item.BOX:
			_break(it)
			return
		it.pos += push
		var n := push.normalized()
		var into := it.vel.dot(n)
		if into < 0.0:
			it.vel -= n * into * 1.4
	var fy := arena.floor_y(it.pos.x, it.pos.z, feet.y - it.vel.y * dt)
	if it.vel.y <= 0.0 and feet.y <= fy and feet.y > fy - 0.8:
		it.pos.y = fy + it.radius()
		_item_on_ground(it, dt)
	if it.pos.y < Tuning.FALL_Y - 4.0:
		it.gone = true

func _item_on_ground(it: Item, dt: float) -> void:
	var flying := it.state == Item.FLYING
	var zone := arena.zone(it.pos.x, it.pos.z) if it.pos.y < 0.8 else "#"
	if zone == "L" and it.kind != Item.ROCKET and it.kind != Item.BOMB:
		it.gone = true
		emit("burn", {"p": it.pos})
		return
	if zone == "L":
		explode(it)
		return
	var belt: Vector2 = Arena.BELTS.get(zone, Vector2.ZERO) * Tuning.BELT_SPEED * dt
	it.pos += Vector3(belt.x, 0, belt.y)
	if flying and (it.kind == Item.ROCKET or it.mod == Powers.EXPLOSIVE):
		explode(it)
		return
	if flying and it.copy and it.kind != Item.BARREL:
		_break(it)
		return
	var fall := -it.vel.y
	it.vel.y = fall * 0.35 if fall > 3.0 else 0.0
	if fall > 3.0:
		emit("land", {"item": it.id, "p": it.pos})
	var rolls := it.kind == Item.BARREL and flying
	var flat := Vector2(it.vel.x, it.vel.z).move_toward(Vector2.ZERO, (5.0 if rolls else (6.0 if zone == "I" else 45.0)) * dt)
	it.vel.x = flat.x
	it.vel.z = flat.y
	# a rolling barrel stays dangerous; everything else is harmless once it touches down
	if flying and not (rolls and flat.length() > 3.0):
		it.vel.x *= 0.4        # first touchdown soaks up most of the speed
		it.vel.z *= 0.4
		_settle(it)

## The throw is over: the object is harmless until picked up again.
func _settle(it: Item) -> void:
	it.state = Item.REST
	it.thrower = -1
	it.power = 1.0
	it.mod = Powers.NONE
	it.target = -1
	if it.copy:
		_break(it)

func _item_hits_fighter(it: Item) -> bool:
	for f in fighters:
		if f.id == it.thrower or not f.active() or f.id in it.hit_ids:
			continue
		var y := clampf(it.pos.y, f.pos.y, f.pos.y + Tuning.HEIGHT)
		if it.pos.distance_to(Vector3(f.pos.x, y, f.pos.z)) > it.radius() + Tuning.RADIUS + (Tuning.CATCH_REACH if f.catch_t > 0.0 else 0.0):
			continue
		if f.shield_t > 0.0:
			it.vel = Vector3(-it.vel.x, it.vel.y if it.kind == Item.ROCKET else 3.0, -it.vel.z)
			it.thrower = f.id
			it.target = -1
			it.age = 0.0
			it.hit_ids.clear()
			emit("bounce", {"p": it.pos})
			return true
		if f.catch_t > 0.0 and f.held_item < 0 and f.held_fighter < 0:
			_settle(it)
			if not it.gone:
				it.state = Item.HELD
				it.holder = f.id
				f.held_item = it.id
			f.catch_t = 0.0
			emit("catch", {"id": f.id, "p": f.pos})
			return true
		it.hit_ids.append(f.id)
		var dir := Vector3(it.vel.x, 0, it.vel.z).normalized()
		var by := it.thrower
		var hurt := damage(f, Tuning.ITEM_DAMAGE[it.kind] * it.power, by, dir * Tuning.ITEM_KNOCK[it.kind])
		if hurt and it.mod == Powers.FREEZE:
			f.slow_t = Tuning.SLOW_TIME
		if it.mod == Powers.EXPLOSIVE:
			explode(it, f.id)
			return true
		if it.target == f.id:
			it.target = -1
		match it.kind:
			Item.ROCKET:
				explode(it, f.id)
				return true
			Item.BOX:
				_break(it)
				return true
			Item.BARREL:
				it.vel *= 0.6
			_:
				it.vel = -dir * 2.5 + Vector3(0, 3, 0)
				_settle(it)
		return it.gone
	return false

func _break(it: Item) -> void:
	it.gone = true
	emit("break", {"item": it.id, "p": it.pos})

## skip: fighter who already took the direct hit.
func explode(it: Item, skip := -1) -> void:
	var h := fighter(it.holder)
	if h:
		h.held_item = -1
	it.gone = true
	var bomb := it.kind == Item.BOMB
	blast(it.pos, Tuning.BOMB_BLAST if bomb else Tuning.ROCKET_BLAST,
		(Tuning.BOMB_BLAST_DAMAGE if bomb else Tuning.ROCKET_BLAST_DAMAGE) * it.power,
		it.thrower if it.thrower >= 0 else it.holder, skip)

func blast(p: Vector3, reach: float, amount: float, by: int, skip := -1) -> void:
	emit("explode", {"p": p, "r": reach})
	for f in fighters:
		if f.id == skip or not f.active():
			continue
		var d := f.pos + Vector3(0, 0.9, 0) - p
		var edge := maxf(0.0, d.length() - Tuning.RADIUS)
		if edge > reach:
			continue
		var share := clampf(1.15 - edge / reach, 0.2, 1.0)
		var dir := Vector3(d.x, 0, d.z).normalized()
		damage(f, amount * share, by, dir * 7.5 * share + Vector3(0, 4.5, 0))
