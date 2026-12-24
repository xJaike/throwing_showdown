class_name Fighter
extends RefCounted
## One player's state and movement. move() depends only on this fighter, the input and
## the arena, so network clients can predict and replay it.

var id := 0
var name := ""
var color := 0
var is_bot := false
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

func forward() -> Vector3:
	return Vector3(cos(facing), 0, sin(facing))

static func clean_stick(input: Dictionary) -> Vector2:
	var v := Vector2(input.get("x", 0.0), input.get("z", 0.0))
	return v.limit_length(1.0) if v.is_finite() else Vector2.ZERO

func tick_timers(dt: float) -> void:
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
	if can_act():
		var stick := clean_stick(input)
		var accel := Tuning.ACCEL_GROUND if grounded else Tuning.ACCEL_AIR
		flat = flat.move_toward(stick * Tuning.RUN_SPEED * carry_mul * (Tuning.SLOW_MULT if slow_t > 0.0 else 1.0), accel * dt)
		if stick.length() > 0.15:
			facing = stick.angle()
		if input.get("jump", false) and grounded:
			vel.y = Tuning.JUMP_SPEED * (0.8 if carry_mul < 0.99 else 1.0)
			grounded = false
	elif grounded:
		flat = flat.move_toward(Vector2.ZERO, 26.0 * dt)
	vel.x = flat.x
	vel.z = flat.y
	vel.y -= Tuning.GRAVITY * dt
	pos += vel * dt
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
