class_name CameraRig
extends Camera3D
## Fixed tilt. Stays close to you and nearby fighters; shows everyone when you only watch.

const PITCH := deg_to_rad(54.0)
const FOV := 38.0
var _target := Vector3.ZERO
var _dist := 27.0
var _shake := 0.0
var bounds := Vector2(12, 8)
var shake_scale := 1.0
var near_limit := 22.5
var far_limit := 30.0

func _ready() -> void:
	fov = FOV
	far = 160.0
	rotation = Vector3(-PITCH, 0, 0)
	current = true

func shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)

func frame(points: Array[Vector3], dt: float, snap := false) -> void:
	var want := Vector3.ZERO
	var dist := 24.0
	if not points.is_empty():
		var lo := points[0]
		var hi := points[0]
		for p in points:
			lo = lo.min(p)
			hi = hi.max(p)
		lo = lo.clamp(Vector3(-bounds.x, 0, -bounds.y), Vector3(bounds.x, 0, bounds.y))
		hi = hi.clamp(Vector3(-bounds.x, 0, -bounds.y), Vector3(bounds.x, 0, bounds.y))
		want = (lo + hi) * 0.5
		var s := get_viewport().get_visible_rect().size
		var half_h := tan(deg_to_rad(FOV) * 0.5)
		var need_x := ((hi.x - lo.x) * 0.5 + 3.6) / (half_h * s.x / maxf(s.y, 1.0))
		var need_z := ((hi.z - lo.z) * 0.5 * sin(PITCH) + 4.4) / half_h
		dist = clampf(maxf(need_x, need_z) + (hi.z - lo.z) * 0.5 * cos(PITCH), near_limit, far_limit)
	var k := 1.0 if snap else 1.0 - exp(-3.0 * dt)
	_target = _target.lerp(want, k)
	_dist = lerpf(_dist, dist, k)
	_shake = move_toward(_shake, 0.0, dt * 2.2)
	var j := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 0.55 * shake_scale
	position = _target + Vector3(0, 0.0, 0.055 * _dist) + basis.z * _dist + basis * j
