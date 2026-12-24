class_name Arena
extends RefCounted
## The floating platform: a rectangle of 2 m tiles in 4 rings, plus blocks to climb on.

const HALF := Vector2(12, 8)
const TILE := 2.0
const RINGS := 4
const NO_FLOOR := -1000.0

var rings_gone := 0
var warn_ring := -1         # ring about to crumble, or -1
var blocks: Array[Dictionary] = []     # {c: Vector2, h: Vector2 half size, top: float}

func _init() -> void:
	for d in [[-5.0, -3.0], [5.0, -3.0], [-5.0, 3.0], [5.0, 3.0]]:
		blocks.append({"c": Vector2(d[0], d[1]), "h": Vector2(1.0, 1.0), "top": 1.0})

func half() -> Vector2:
	return HALF - Vector2.ONE * TILE * rings_gone

func has_floor(x: float, z: float) -> bool:
	if rings_gone >= RINGS:
		return false
	var h := half()
	return absf(x) <= h.x and absf(z) <= h.y

## Ring index of a tile centre: 0 is the outermost.
static func ring_of(x: float, z: float) -> int:
	return int(minf(HALF.x - absf(x), HALF.y - absf(z)) / TILE)

func block_present(b: Dictionary) -> bool:
	return has_floor(b.c.x, b.c.y)

## Height of the ground under a point whose feet are at y, or NO_FLOOR.
func floor_y(x: float, z: float, y: float) -> float:
	for b in blocks:
		if y >= b.top - 0.15 and absf(x - b.c.x) <= b.h.x + 0.15 and absf(z - b.c.y) <= b.h.y + 0.15 and block_present(b):
			return b.top
	return 0.0 if has_floor(x, z) else NO_FLOOR

## Pushes a circle at height y out of block sides. Returns the push (zero = free).
func push_out(p: Vector3, radius: float) -> Vector3:
	for b in blocks:
		if p.y >= b.top - 0.15 or p.y < -0.5 or not block_present(b):
			continue
		var d := Vector2(p.x - b.c.x, p.z - b.c.y)
		var n := d.clamp(-b.h, b.h)
		var away := d - n
		var dist := away.length()
		if dist >= radius:
			continue
		if dist > 0.0001:
			away *= (radius - dist) / dist
		else:   # centre is inside: leave through the nearest side
			var ox: float = b.h.x + radius - absf(d.x)
			var oz: float = b.h.y + radius - absf(d.y)
			away = Vector2(ox * (1.0 if d.x >= 0.0 else -1.0), 0) if ox < oz else Vector2(0, oz * (1.0 if d.y >= 0.0 else -1.0))
		return Vector3(away.x, 0, away.y)
	return Vector3.ZERO

func start_pos(i: int, n: int) -> Vector3:
	var a := TAU * (float(i) + 0.5) / float(maxi(n, 1))
	return Vector3(cos(a) * 8.5, 0, sin(a) * 6.0)

## Random open spot on the remaining floor, in the middle `share` of it.
func random_spot(rng: RandomNumberGenerator, share := 0.9) -> Vector3:
	var h := half().max(Vector2(1, 1)) * share
	var p := Vector3.ZERO
	for i in 12:
		p = Vector3(rng.randf_range(-h.x, h.x), 0, rng.randf_range(-h.y, h.y))
		if push_out(p, 0.8) == Vector3.ZERO:
			break
	return p
