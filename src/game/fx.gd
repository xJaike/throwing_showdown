class_name Fx
extends Node3D
## Short-lived effects: bursts of chunks, explosion flashes, shock rings and dust.

var _live: Array[Dictionary] = []

func burst(p: Vector3, c: Color, n := 12, speed := 6.0, size := 0.16) -> void:
	var e := CPUParticles3D.new()
	e.mesh = MeshKit.box(Vector3.ONE * size)
	e.material_override = MeshKit.mat(c, 0.9, 0.35)
	e.amount = n
	e.one_shot = true
	e.explosiveness = 1.0
	e.lifetime = 0.6
	e.direction = Vector3.UP
	e.spread = 80.0
	e.initial_velocity_min = speed * 0.5
	e.initial_velocity_max = speed
	e.gravity = Vector3(0, -16, 0)
	e.angular_velocity_min = -400.0
	e.angular_velocity_max = 400.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	e.scale_amount_curve = shrink
	add_child(e)
	e.position = p
	e.emitting = true
	_live.append({"n": e, "t": 0.0, "life": 1.0, "kind": "burst"})

func explosion(p: Vector3, r: float) -> void:
	for row in [[Color(1.0, 0.72, 0.25, 0.85), 0.32, 1.0], [Color(1.0, 0.95, 0.8, 0.95), 0.18, 0.6]]:
		var m: StandardMaterial3D = MeshKit.mat(row[0], 1.0, 2.0).duplicate()
		var n := MeshKit.add(self, MeshKit.ball(1.0, 20), m, p)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_live.append({"n": n, "t": 0.0, "life": row[1], "kind": "grow", "r": r * row[2], "m": m})
	ring(p, r * 1.25, Color(1, 1, 1, 0.8))
	burst(p, Color("#ff8a2b"), 22, 11.0, 0.24)

func bolt(p: Vector3) -> void:
	var m: StandardMaterial3D = MeshKit.mat(Color(1.0, 0.95, 0.6, 0.95), 1.0, 4.0).duplicate()
	var at := p
	for i in 5:         # a jagged column of light
		var to := p + Vector3(randf_range(-0.7, 0.7), (i + 1) * 3.2, randf_range(-0.7, 0.7))
		var n := MeshKit.add(self, MeshKit.tube(0.14, 0.14, at.distance_to(to), 6), m, (at + to) * 0.5)
		n.quaternion = Quaternion(Vector3.UP, (to - at).normalized())
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_live.append({"n": n, "t": 0.0, "life": 0.22, "kind": "fade", "m": m})
		at = to

func ring(p: Vector3, r: float, c: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.86
	t.outer_radius = 1.0
	t.ring_segments = 6
	var m: StandardMaterial3D = MeshKit.mat(c, 1.0, 1.0).duplicate()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var n := MeshKit.add(self, t, m, p)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_live.append({"n": n, "t": 0.0, "life": 0.4, "kind": "grow", "r": r, "m": m})

func _process(dt: float) -> void:
	for e in _live:
		e.t += dt
		if e.kind == "grow":
			var k: float = clampf(e.t / e.life, 0.0, 1.0)
			e.n.scale = Vector3.ONE * maxf(0.05, e.r * (1.0 - pow(1.0 - k, 3.0)))
			e.m.albedo_color.a = 0.9 * (1.0 - k)
	for e in _live:
		if e.kind == "fade":
			e.m.albedo_color.a = 1.0 - clampf(e.t / e.life, 0.0, 1.0)
	for e in _live.filter(func(x): return x.t >= x.life):
		e.n.queue_free()
	_live = _live.filter(func(x): return x.t < x.life)
