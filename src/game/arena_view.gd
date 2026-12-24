class_name ArenaView
extends Node3D
## Draws a stage: tiles grouped by ring so sudden death can drop them, hazards and sky.

const THEMES := [
	{"a": "#dcb277", "b": "#cc9c62", "side": "#a8694a", "block": "#3f8f78", "cap": "#63b98a", "top": "#2a6fb0", "low": "#a9dcf0", "puff": "#dcecf7"},
	{"a": "#6d6570", "b": "#5d5661", "side": "#3a3238", "block": "#8a4a3a", "cap": "#b5644a", "top": "#3a1420", "low": "#d8643a", "puff": "#5a3138"},
	{"a": "#a9c0d0", "b": "#98b1c4", "side": "#7896ad", "block": "#6c8fb5", "cap": "#c4d6e4", "top": "#3c5f9a", "low": "#cfe6f5", "puff": "#f2f8fc"},
	{"a": "#8fae6a", "b": "#7f9e5c", "side": "#7a5a40", "block": "#9a8f80", "cap": "#bcb09c", "top": "#e0884a", "low": "#ffdca0", "puff": "#ffe9cc"},
	{"a": "#8a93a3", "b": "#7b8494", "side": "#4a5160", "block": "#c9862e", "cap": "#f0b040", "top": "#39424f", "low": "#8fa0b0", "puff": "#68747f"},
	{"a": "#5f7088", "b": "#53637a", "side": "#333f52", "block": "#46587a", "cap": "#7088b0", "top": "#141a30", "low": "#46557a", "puff": "#39445f"},
	{"a": "#c9a6d8", "b": "#b993c9", "side": "#7a5a90", "block": "#4f8fae", "cap": "#79bcd8", "top": "#5a4fa8", "low": "#f0c4d8", "puff": "#f6e2ee"},
]

var rings: Array[Node3D] = []
var _spikes: Array = []         # [node, kind]
var spike_spots := {}           # kind -> tile centres, for sound
var _belts: Array = []          # [node, direction]
var _marks: Array[MeshInstance3D] = []
var _lava: StandardMaterial3D
var _sun: DirectionalLight3D
var _t := 0.0

func setup(arena: Arena) -> void:
	var th: Dictionary = THEMES[arena.stage]
	for r in arena.rings:
		var n := Node3D.new()
		add_child(n)
		rings.append(n)
		var spots := {}
		for row in arena.rows:
			for c in arena.cols:
				if arena.ring_at(Vector2i(c, row)) != r:
					continue
				var ch: String = arena.map[row][c]
				if ch == ".":
					continue
				var p := arena.tile_center(c, row)
				var kind := ch
				if ch in ["#", "B", "H"]:
					kind = "a" if (c + row) % 2 == 0 else "b"
				if not spots.has(kind):
					spots[kind] = []
				spots[kind].append(Vector3(p.x, 0, p.y))
		_ring(n, spots, th, r)
	for b in arena.blocks:
		var n := rings[arena.ring_at(arena.tile_of(b.c.x, b.c.y))]
		MeshKit.add(n, MeshKit.box(Vector3(2, b.top - 0.1, 2)), MeshKit.mat(Color(th.block)), Vector3(b.c.x, (b.top - 0.1) * 0.5, b.c.y))
		MeshKit.add(n, MeshKit.box(Vector3(2.06, 0.16, 2.06)), MeshKit.mat(Color(th.cap)), Vector3(b.c.x, b.top - 0.08, b.c.y))
	if arena.storm:
		for i in Tuning.STORM_BOLTS:
			var m := MeshKit.add(self, MeshKit.tube(1.0, 1.0, 0.04, 32), MeshKit.mat(Color(1.0, 0.9, 0.3, 0.5), 1.0, 1.2))
			m.visible = false
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_marks.append(m)
	_sky(th, arena)

func _ring(n: Node3D, spots: Dictionary, th: Dictionary, r: int) -> void:
	var flat := MeshKit.box(Vector3(1.96, 0.5, 1.96))
	for k in spots:
		var at: Array = spots[k]
		_multi(n, at, MeshKit.box(Vector3(2, 0.9 + r * 0.45, 2)), MeshKit.mat(Color(th.side)), Vector3(0, -0.52 - r * 0.225, 0))
		match k:
			"a", "b":
				_multi(n, at, flat, _own(Color(th[k])), Vector3(0, -0.25, 0)).set_meta("tile", true)
			"I":
				_multi(n, at, MeshKit.box(Vector3(2, 0.5, 2)), MeshKit.mat(Color("#5fa9d0"), 0.15), Vector3(0, -0.25, 0))
				_multi(n, at, MeshKit.box(Vector3(1.1, 0.02, 0.07)), MeshKit.mat(Color("#a5dcf2"), 0.2), Vector3(0.1, 0.0, 0.2), 0.7)
			"L":
				if _lava == null:
					_lava = _own(Color("#ff5a1a"))
					_lava.emission_enabled = true
					_lava.emission = Color("#ff4a10")
				_multi(n, at, MeshKit.box(Vector3(2, 0.5, 2)), _lava, Vector3(0, -0.29, 0))
				_multi(n, at, MeshKit.ball(0.3, 8), MeshKit.mat(Color("#ffc040"), 1.0, 1.5), Vector3(0.3, -0.2, -0.3))
			"S", "T":
				_multi(n, at, flat, MeshKit.mat(Color("#4d5563")), Vector3(0, -0.25, 0))
				for o in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
					_multi(n, at, MeshKit.tube(0.22, 0.22, 0.02, 10), MeshKit.mat(Color("#20242e")), Vector3(o.x, 0.005, o.y))
				var up := Node3D.new()
				n.add_child(up)
				for o in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
					_multi(up, at, MeshKit.tube(0.0, 0.18, 0.95, 8), MeshKit.mat(Color("#e4e9f0"), 0.3), Vector3(o.x, -0.48, o.y))
				_spikes.append([up, k])
				spike_spots[k] = spike_spots.get(k, []) + at
			_:
				_multi(n, at, flat, MeshKit.mat(Color("#3a4150")), Vector3(0, -0.25, 0))
				var arrows := Node3D.new()
				n.add_child(arrows)
				var d: Vector2 = Arena.BELTS[k]
				var wedge := PrismMesh.new()
				wedge.size = Vector3(1.0, 0.6, 0.02)
				var turn := Basis(Vector3.UP, -d.angle() - PI / 2) * Basis(Vector3.RIGHT, -PI / 2)
				_multi(arrows, at, wedge, MeshKit.mat(Color("#ffc928"), 0.8, 0.3), Vector3(0, 0.012, 0), 0.0, turn)
				_belts.append([arrows, d])

func set_shadow(on: bool) -> void:
	_sun.shadow_enabled = on

func _own(c: Color) -> StandardMaterial3D:
	return MeshKit.mat(c).duplicate()

func _multi(parent: Node3D, spots: Array, mesh: Mesh, m: Material, off: Vector3, turn := 0.0, basis_in := Basis()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(basis_in.rotated(Vector3.UP, turn), spots[i] + off))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	parent.add_child(n)
	return n

func _sky(th: Dictionary, arena: Arena) -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(th.top)
	sky.sky_horizon_color = Color(th.low)
	sky.ground_bottom_color = Color(th.top).lerp(Color(th.low), 0.35)
	sky.ground_horizon_color = Color(th.low)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bcd6ff").lerp(Color(th.low), 0.3)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.05, 0.55, 0)
	sun.light_color = Color("#fff0d6")
	sun.light_energy = 0.7 if arena.storm else 0.95
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":   # older phones: OpenGL adds light brighter
		sun.light_energy *= 0.42
		env.ambient_light_energy *= 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)
	_sun = sun
	add_to_group("sun")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var puff := MeshKit.mat(Color(th.puff), 1.0, 0.1)
	for i in 22:
		var a := TAU * i / 22.0
		var c := Vector3(cos(a) * (arena.full.x + rng.randf_range(6, 20)), rng.randf_range(-16, -11), sin(a) * (arena.full.y + rng.randf_range(5, 18)))
		for k in 3:
			var n := MeshKit.add(self, MeshKit.ball(1.0, 10), puff, c + Vector3(k * 2.0 - 2.0, rng.randf() * 0.5, rng.randf() * 1.5), Vector3.ZERO, Vector3(2.4, 1.1, 1.7) * rng.randf_range(0.7, 1.3))
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func render(arena: Arena, time: float, dt: float) -> void:
	_t += dt
	for r in rings.size():
		var n := rings[r]
		if r < arena.rings_gone:
			n.position.y -= dt * (3.0 + absf(n.position.y) * 2.5)
			n.position.x = 0.0
			n.visible = n.position.y > -45.0
		elif r == arena.warn_ring:
			n.position = Vector3(sin(_t * 47.0) * 0.05, -absf(sin(_t * 31.0)) * 0.07, 0)
			var c := Color("#f0442c") if fmod(_t, 0.4) < 0.2 else Color("#e8a070")
			for k in n.get_children():
				if k.has_meta("tile"):
					k.material_override.albedo_color = c
	if _lava:
		_lava.emission_energy_multiplier = 0.9 + 0.35 * sin(_t * 2.2)
	for s in _spikes:
		var st := Arena.spike_state(s[1], time)
		var want := 0.0 if st == 0 else (0.22 + 0.05 * sin(_t * 50.0) if st == 1 else 0.95)
		s[0].position.y = move_toward(s[0].position.y, want, dt * (12.0 if st == 2 else 2.5))
	for b in _belts:
		var k := fposmod(_t * Tuning.BELT_SPEED, 2.0) - 1.0
		b[0].position = Vector3(b[1].x, 0, b[1].y) * k * 0.45
	var strikes := arena.strikes(time)
	for i in _marks.size():
		_marks[i].visible = i < strikes.size()
		if i < strikes.size():
			var k: float = 1.0 - strikes[i].left / Tuning.STORM_WARN
			_marks[i].position = strikes[i].p + Vector3(0, 0.05, 0)
			_marks[i].scale = Vector3(Tuning.BOLT_REACH, 1, Tuning.BOLT_REACH) * (0.3 + 0.7 * k)
