class_name MatchSim
extends RefCounted
## The whole match: rules, fighters and objects. No nodes, no engine physics.
## step() takes {fighter id: input} and returns the events of that tick for effects,
## sound and network. Inputs: {x, z, grab, jump, power}; buttons are "pressed this tick".

var arena := Arena.new()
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

static func create(roster: Array, seed_value: int) -> MatchSim:
	var s := MatchSim.new()
	s.rng.seed = seed_value
	s.countdown = Tuning.COUNTDOWN
	for i in roster.size():
		var f := Fighter.new()
		f.id = i
		f.name = roster[i].get("name", "Player")
		f.color = int(roster[i].get("color", i))
		f.is_bot = roster[i].get("is_bot", false)
		f.pos = s.arena.start_pos(i, roster.size())
		f.facing = Vector2(-f.pos.x, -f.pos.z).angle()
		s.fighters.append(f)
	for i in s._stock_target():
		s.spawn_item(s._random_kind(), s.arena.random_spot(s.rng))
	return s

## Empty arena with no countdown or object spawning (tests).
static func bare(n: int) -> MatchSim:
	var roster := []
	for i in n:
		roster.append({"name": "P%d" % (i + 1)})
	var s := create(roster, 1)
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
	if t < 0.0 or arena.rings_gone >= Arena.RINGS:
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
	f.tick_timers(dt)
	if f.held_by >= 0:
		_struggle(f, input, dt)
		return
	if f.can_act() and input.get("grab", false):
		if f.held_item >= 0 or f.held_fighter >= 0:
			var stick := Fighter.clean_stick(input)
			if stick.length() > 0.15:
				f.facing = stick.angle()
			_throw(f)
		else:
			_grab(f)
	f.carry_mul = _carry_mul(f)
	var touched := f.move(input, arena, dt)
	if f.thrown:
		_step_thrown(f, touched)
	if f.pos.y < Tuning.FALL_Y:
		_fell(f)

func _carry_mul(f: Fighter) -> float:
	if f.held_fighter >= 0:
		return Tuning.CARRY_FIGHTER_SPEED
	var it := item(f.held_item)
	return Tuning.ITEM_CARRY[it.kind] if it else 1.0

func _struggle(f: Fighter, input: Dictionary, dt: float) -> void:
	f.escape -= dt / Tuning.ESCAPE_TIME
	for b in ["grab", "jump", "power"]:
		if input.get(b, false):
			f.escape -= Tuning.MASH_VALUE
			break
	if f.escape <= 0.0:
		var h := fighter(f.held_by)
		_release(h)
		f.vel = -h.forward() * 4.0 + Vector3(0, 5, 0)
		h.stun_t = maxf(h.stun_t, 0.3)
		emit("escape", {"id": f.id})

func _grab(f: Fighter) -> void:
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
		if o == f or not o.active() or o.held_by >= 0 or o.thrown or o.protect_t > 0.0 or o.nograb_t > 0.0:
			continue
		var d := _reach(f, o.pos, Tuning.GRAB_REACH_FIGHTER)
		if d < best:
			best = d
			target = o
	f.protect_t = 0.0
	if target:
		_drop_all(target)
		target.held_by = f.id
		target.escape = 1.0
		target.vel = Vector3.ZERO
		f.held_fighter = target.id
		_credit(target, f.id)
		emit("grab_fighter", {"id": f.id, "target": target.id})
	elif target_item:
		target_item.state = Item.HELD
		target_item.holder = f.id
		target_item.thrower = -1
		f.held_item = target_item.id
		if target_item.kind == Item.BOMB and target_item.fuse < 0.0:
			target_item.fuse = Tuning.BOMB_FUSE
		emit("pickup", {"id": f.id, "item": target_item.id})
	else:
		emit("miss", {"id": f.id})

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
	if f.held_fighter >= 0:
		var t := fighter(f.held_fighter)
		_release(f)
		t.thrown = true
		t.thrown_by = f.id
		t.mercy_t = 0.0
		t.pos = f.pos + Vector3(0, 1.0, 0) + dir * 0.6
		t.vel = dir * Tuning.THROW_FIGHTER_SPEED + Vector3(0, Tuning.THROW_FIGHTER_UP, 0)
		_credit(t, f.id)
		emit("throw", {"id": f.id, "target": t.id})
		return
	var it := item(f.held_item)
	f.held_item = -1
	if it == null:
		return
	it.holder = -1
	it.thrower = f.id
	launch(it, f.pos + Vector3(0, 1.2, 0) + dir * 0.6, dir * Tuning.ITEM_SPEED[it.kind] + Vector3(0, Tuning.ITEM_UP[it.kind], 0))
	emit("throw", {"id": f.id, "item": it.id})

func launch(it: Item, from: Vector3, vel: Vector3) -> void:
	it.state = Item.FLYING
	it.pos = from
	it.vel = vel
	it.age = 0.0
	it.power = 1.0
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
	if f.held_fighter >= 0:
		_release(f)
	var it := item(f.held_item)
	f.held_item = -1
	if it:
		it.holder = -1
		it.state = Item.REST
		it.vel = Vector3(0, 2, 0)

func _step_thrown(f: Fighter, touched: String) -> void:
	for o in fighters:
		if o == f or o.id == f.thrown_by or not o.active() or o.held_by >= 0:
			continue
		if Vector2(o.pos.x - f.pos.x, o.pos.z - f.pos.z).length() < Tuning.RADIUS * 2.2 and absf(o.pos.y - f.pos.y) < Tuning.HEIGHT:
			var push := Vector3(f.vel.x, 0, f.vel.z).normalized()
			damage(o, Tuning.THROWN_DAMAGE, f.thrown_by, push * 5.5)
			f.vel = -push * 2.0 + Vector3(0, 2, 0)
			_thrown_impact(f)
			return
	if touched != "":
		_thrown_impact(f)

func _thrown_impact(f: Fighter) -> void:
	f.thrown = false
	f.nograb_t = Tuning.NOGRAB_TIME
	damage(f, Tuning.THROWN_DAMAGE, f.thrown_by)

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
	f.protect_t = Tuning.PROTECT_TIME
	emit("respawn", {"id": f.id})

func _credit(f: Fighter, by: int) -> void:
	if by >= 0 and by != f.id:
		f.last_hit_by = by
		f.last_hit_t = Tuning.CREDIT_TIME

## All harm except falling goes through here.
func damage(f: Fighter, amount: float, by: int, knock := Vector3.ZERO) -> bool:
	if over or not f.active() or f.protect_t > 0.0 or f.mercy_t > 0.0:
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
		f.stun_t = maxf(f.stun_t, Tuning.KNOCKDOWN_TIME)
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
			t.pos = f.pos + Vector3(0, Tuning.CARRY_Y, 0)
			t.vel = f.vel
			t.facing = f.facing
			t.grounded = false

# ------------------------------------------------------------------ objects

func _stock_target() -> int:
	return mini(Tuning.MAX_ITEMS, 6 + fighters.size())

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
	if not spawning or arena.rings_gone >= Arena.RINGS:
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
		it.pos = h.pos + Vector3(0, Tuning.CARRY_Y + it.radius(), 0)
		it.vel = Vector3.ZERO
		return
	it.age += dt
	var flying := it.state == Item.FLYING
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
		if flying and it.kind == Item.ROCKET:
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
	if flying and it.kind == Item.ROCKET:
		explode(it)
		return
	var fall := -it.vel.y
	it.vel.y = fall * 0.35 if fall > 3.0 else 0.0
	if fall > 3.0:
		emit("land", {"item": it.id, "p": it.pos})
	var rolls := it.kind == Item.BARREL and flying
	var flat := Vector2(it.vel.x, it.vel.z).move_toward(Vector2.ZERO, (5.0 if rolls else 30.0) * dt)
	it.vel.x = flat.x
	it.vel.z = flat.y
	# a rolling barrel stays dangerous; everything else is harmless once it touches down
	if flying and not (rolls and flat.length() > 3.0):
		it.state = Item.REST
		it.thrower = -1

func _item_hits_fighter(it: Item) -> bool:
	for f in fighters:
		if f.id == it.thrower or not f.active() or f.id in it.hit_ids:
			continue
		var y := clampf(it.pos.y, f.pos.y, f.pos.y + Tuning.HEIGHT)
		if it.pos.distance_to(Vector3(f.pos.x, y, f.pos.z)) > it.radius() + Tuning.RADIUS:
			continue
		it.hit_ids.append(f.id)
		var dir := Vector3(it.vel.x, 0, it.vel.z).normalized()
		var by := it.thrower
		damage(f, Tuning.ITEM_DAMAGE[it.kind] * it.power, by, dir * Tuning.ITEM_KNOCK[it.kind])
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
				it.state = Item.REST
				it.thrower = -1
		return false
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
