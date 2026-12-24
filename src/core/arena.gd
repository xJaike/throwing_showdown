class_name Arena
extends RefCounted
## One stage: floor tiles in rings (sudden death removes them from outside in), blocks and
## hazards. Hazards are pure functions of place and match time, so nothing needs syncing.

const TILE := 2.0
const NO_FLOOR := -1000.0
const BELTS := {">": Vector2(1, 0), "<": Vector2(-1, 0), "^": Vector2(0, -1), "v": Vector2(0, 1)}

var stage := 0
var map: Array = []
var cols := 0
var rows := 0
var full := Vector2.ZERO        # half size
var rings := 0
var storm := false
var seed_value := 1
var rings_gone := 0
var warn_ring := -1             # ring about to crumble, or -1
var blocks: Array[Dictionary] = []     # {c: Vector2, h: Vector2 half size, top: float}
var _nav: AStarGrid2D
var _nav_rings := -1

func _init(stage_id := Stages.YARD, seed_v := 1) -> void:
	stage = stage_id
	seed_value = seed_v
	var s: Dictionary = Stages.LIST[stage]
	map = s.map
	storm = s.get("storm", false)
	rows = map.size()
	cols = map[0].length()
	full = Vector2(cols, rows) * TILE * 0.5
	rings = mini(cols, rows) / 2
	for r in rows:
		for c in cols:
			if map[r][c] in ["B", "H"]:
				blocks.append({"c": tile_center(c, r), "h": Vector2.ONE, "top": 1.0 if map[r][c] == "B" else 1.4})

func tile_center(c: int, r: int) -> Vector2:
	return Vector2(c * TILE + 1.0, r * TILE + 1.0) - full

func tile_of(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int(floorf((x + full.x) / TILE)), 0, cols - 1), clampi(int(floorf((z + full.y) / TILE)), 0, rows - 1))

func ring_at(t: Vector2i) -> int:
	return mini(mini(t.x, cols - 1 - t.x), mini(t.y, rows - 1 - t.y))

## Map character under a point, or "." when there is no floor.
func zone(x: float, z: float) -> String:
	if not (absf(x) <= full.x and absf(z) <= full.y):
		return "."
	var t := tile_of(x, z)
	return "." if ring_at(t) < rings_gone else map[t.y][t.x]

func has_floor(x: float, z: float) -> bool:
	return zone(x, z) != "."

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
	var total := Vector3.ZERO
	for b in blocks:
		if p.y >= b.top - 0.15 or p.y < -0.5 or absf(p.x - b.c.x) > 3.0 or absf(p.z - b.c.y) > 3.0 or not block_present(b):
			continue
		var d := Vector2(p.x + total.x - b.c.x, p.z + total.z - b.c.y)
		var away: Vector2 = d - d.clamp(-b.h, b.h)
		var dist := away.length()
		if dist >= radius:
			continue
		if dist > 0.0001:
			away *= (radius - dist) / dist
		else:   # centre is inside: leave through the nearest side
			var ox: float = b.h.x + radius - absf(d.x)
			var oz: float = b.h.y + radius - absf(d.y)
			away = Vector2(ox * (1.0 if d.x >= 0.0 else -1.0), 0) if ox < oz else Vector2(0, oz * (1.0 if d.y >= 0.0 else -1.0))
		total += Vector3(away.x, 0, away.y)
	return total

func belt(x: float, z: float) -> Vector2:
	return BELTS.get(zone(x, z), Vector2.ZERO)

# ------------------------------------------------------------------ hazards over time

## Spikes: 0 = down, 1 = warning, 2 = up.
static func spike_state(kind: String, time: float) -> int:
	var t := fposmod(time + (Tuning.SPIKE_PERIOD * 0.5 if kind == "T" else 0.0), Tuning.SPIKE_PERIOD)
	if t < Tuning.SPIKE_PERIOD - Tuning.SPIKE_UP - Tuning.SPIKE_WARN:
		return 0
	return 1 if t < Tuning.SPIKE_PERIOD - Tuning.SPIKE_UP else 2

## Lightning wave k lands at this time.
static func wave_time(k: int) -> float:
	return Tuning.STORM_FIRST + k * Tuning.STORM_EVERY

func wave_spots(k: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, k])
	var out: Array[Vector3] = []
	for i in Tuning.STORM_BOLTS:
		out.append(random_spot(rng, 0.95))
	return out

## Strikes being announced right now: {p, left} with left counting down to impact.
func strikes(time: float) -> Array:
	if not storm:
		return []
	var k := int(ceilf((time - Tuning.STORM_FIRST) / Tuning.STORM_EVERY))
	if k < 0 or wave_time(k) - time > Tuning.STORM_WARN:
		return []
	return wave_spots(k).map(func(p): return {"p": p, "left": wave_time(k) - time})

## Somewhere a sensible player would not stand.
func unsafe(x: float, z: float, time := 0.0) -> bool:
	var c := zone(x, z)
	if c == "." or c == "L":
		return true
	if c in ["S", "T"]:
		return spike_state(c, time) > 0 or spike_state(c, time + 0.5) > 0
	return false

# ------------------------------------------------------------------ places

func _open(t: Vector2i) -> bool:
	return ring_at(t) >= rings_gone and map[t.y][t.x] in ["#", "I", "<", ">", "^", "v"]

## Start places on an oval, moved to the nearest open tile.
func start_pos(i: int, n: int) -> Vector3:
	var a := TAU * (float(i) + 0.5) / float(maxi(n, 1))
	var want := Vector2(cos(a) * full.x * 0.7, sin(a) * full.y * 0.75)
	if _open(tile_of(want.x, want.y)):
		return Vector3(want.x, 0, want.y)
	var best := Vector2.ZERO
	var bd := INF
	for r in rows:
		for c in cols:
			var p := tile_center(c, r)
			if _open(Vector2i(c, r)) and p.distance_to(want) < bd:
				bd = p.distance_to(want)
				best = p
	return Vector3(best.x, 0, best.y)

## Random open spot on the remaining floor, in the middle `share` of it.
func random_spot(rng: RandomNumberGenerator, share := 0.9) -> Vector3:
	var h := (full - Vector2.ONE * TILE * rings_gone).max(Vector2(1, 1)) * share
	for i in 40:
		var p := Vector3(rng.randf_range(-h.x, h.x), 0, rng.randf_range(-h.y, h.y))
		if _open(tile_of(p.x, p.z)) and push_out(p, 0.8) == Vector3.ZERO:
			return p
	return Vector3.ZERO

## Direction to walk from a to b around holes, lava and blocks (used by bots).
func path_dir(a: Vector3, b: Vector3) -> Vector2:
	var line := Vector2(b.x - a.x, b.z - a.z)
	var steps := int(line.length() / 0.8)
	var clear := true
	for i in range(1, steps + 1):
		var p := Vector2(a.x, a.z) + line * i / float(steps)
		if zone(p.x, p.y) in [".", "L", "H", "B"]:
			clear = false
			break
	if clear:
		return line.normalized()
	if _nav == null or _nav_rings != rings_gone:
		_nav_rings = rings_gone
		_nav = AStarGrid2D.new()
		_nav.region = Rect2i(0, 0, cols, rows)
		_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_nav.update()
		for r in rows:
			for c in cols:
				var ch: String = map[r][c]
				var t := Vector2i(c, r)
				_nav.set_point_solid(t, ch in [".", "L"] or ring_at(t) < rings_gone)
				_nav.set_point_weight_scale(t, 4.0 if ch in ["B", "H", "S", "T"] else 1.0)
	var path := _nav.get_id_path(tile_of(a.x, a.z), tile_of(b.x, b.z), true)
	if path.size() < 2:
		return line.normalized()
	var next := tile_center(path[1].x, path[1].y)
	return Vector2(next.x - a.x, next.y - a.z).normalized()

## Shortest way off the floor from here.
func nearest_drop(p: Vector3) -> Dictionary:
	for d in range(1, 40):
		for i in 16:
			var v := Vector2.from_angle(TAU * i / 16.0)
			if not has_floor(p.x + v.x * d, p.z + v.y * d):
				return {"dir": v, "dist": float(d)}
	return {"dir": Vector2.RIGHT, "dist": 99.0}
