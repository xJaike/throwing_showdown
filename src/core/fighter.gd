class_name Fighter
extends RefCounted
## One player's state and movement. move() depends only on this fighter, the input and
## the arena, so network clients can predict and replay it.

enum { IDLE, REACH, LIFT, WINDUP, MISS }

var id := 0
var name := ""
var color := 0
var is_bot := false
var look: Array = [0, 0, 0, 0]
var act := IDLE             # grabbing and throwing take time
var act_t := 0.0
var act_len := 1.0
var pos := Vector3.ZERO     # feet
var vel := Vector3.ZERO
var facing := 0.0           # angle on the floor: 0 = +x, PI/2 = +z
var grounded := true
var lp := Tuning.START_LP
var out := false
var kos := 0
var held_item := -1
var held_fighter := -1
var held_by := -1
var escape := 0.0           # 1 = just grabbed, 0 = free
var thrown := false
var thrown_by := -1
var stun_t := 0.0           # knocked down: no control
var protect_t := 0.0
var nograb_t := 0.0
var mercy_t := 0.0          # just hit: cannot be damaged again yet
var respawn_t := 0.0        # > 0: waiting off the field
var carry_mul := 1.0
var power := -1             # Powers id
var cool_t := 0.0
var armed := false          # next throw carries the power
var catch_t := 0.0
var shield_t := 0.0
var slow_t := 0.0
var throw_mod := -1         # power riding on this thrown body
var last_hit_by := -1
var last_hit_t := 0.0

func active() -> bool:
	return not out and respawn_t <= 0.0

func can_act() -> bool:
	return active() and stun_t <= 0.0 and held_by < 0 and not thrown

func start(what: int, secs: float) -> void:
	act = what
	act_t = secs
	act_len = secs

## 0 at the start of the current action, 1 at its end.
func act_progress() -> float:
	return clampf(1.0 - act_t / maxf(act_len, 0.01), 0.0, 1.0)

## How far a held thing has been raised: 0 at the feet, 1 overhead.
func lifted() -> float:
	return smoothstep(0.0, 1.0, act_progress()) if act == LIFT else 1.0

## How far the body leans back while winding up a throw (radians).
func lean() -> float:
	return 0.42 * act_progress() if act == WINDUP else 0.0

func carry_point(height: float) -> Vector3:
	if act == WINDUP:
		return pos - forward() * sin(lean()) * height + Vector3(0, cos(lean()) * height, 0)
	var k := lifted()
	return pos + forward() * 0.75 * (1.0 - k) + Vector3(0, lerpf(0.25, height, k), 0)

func forward() -> Vector3:
	return Vector3(cos(facing), 0, sin(facing))

static func clean_stick(input: Dictionary) -> Vector2:
	var v := Vector2(input.get("x", 0.0), input.get("z", 0.0))
	return v.limit_length(1.0) if v.is_finite() else Vector2.ZERO

func tick_timers(dt: float) -> void:
	if act != IDLE:
		act_t -= dt
		if act_t <= 0.0:
			act = IDLE
			act_t = 0.0
	stun_t = maxf(0.0, stun_t - dt)
	protect_t = maxf(0.0, protect_t - dt)
	nograb_t = maxf(0.0, nograb_t - dt)
	mercy_t = maxf(0.0, mercy_t - dt)
	cool_t = maxf(0.0, cool_t - dt)
	catch_t = maxf(0.0, catch_t - dt)
	shield_t = maxf(0.0, shield_t - dt)
	slow_t = maxf(0.0, slow_t - dt)
	last_hit_t = maxf(0.0, last_hit_t - dt)

## Walks, jumps, falls and collides. Returns "land" or "wall" when a flying body touches.
func move(input: Dictionary, arena: Arena, dt: float) -> String:
	var touched := ""
	var flat := Vector2(vel.x, vel.z)
	var ice := grounded and pos.y < 0.3 and arena.zone(pos.x, pos.z) == "I"
	if can_act():
		var stick := clean_stick(input)
		var accel := Tuning.ICE_ACCEL if ice else (Tuning.ACCEL_GROUND if grounded else Tuning.ACCEL_AIR)
		flat = flat.move_toward(stick * Tuning.RUN_SPEED * Tuning.ACT_SPEED[act] * carry_mul * (Tuning.SLOW_MULT if slow_t > 0.0 else 1.0), accel * dt)
		if stick.length() > 0.15 and act != REACH and act != LIFT:
			facing = stick.angle()
		if input.get("jump", false) and grounded and act == IDLE:
			vel.y = Tuning.JUMP_SPEED * (0.8 if carry_mul < 0.99 else 1.0)
			grounded = false
	elif grounded:
		flat = flat.move_toward(Vector2.ZERO, (Tuning.ICE_FRICTION if ice else 22.0) * dt)
	vel.x = flat.x
	vel.z = flat.y
	vel.y -= Tuning.GRAVITY * dt
	pos += vel * dt
	if grounded and pos.y < 0.3:
		var belt := arena.belt(pos.x, pos.z) * Tuning.BELT_SPEED * dt
		pos += Vector3(belt.x, 0, belt.y)
	var push := arena.push_out(pos, Tuning.RADIUS)
	if push != Vector3.ZERO:
		pos += push
		var n := push.normalized()
		var into := vel.dot(n)
		if into < 0.0:
			vel -= n * into
			touched = "wall"
	var fy := arena.floor_y(pos.x, pos.z, pos.y - vel.y * dt)
	if vel.y <= 0.0 and pos.y <= fy and pos.y > fy - 0.6:
		pos.y = fy
		vel.y = 0.0
		if not grounded:
			touched = "land"
		grounded = true
	else:
		grounded = false
	return touched
