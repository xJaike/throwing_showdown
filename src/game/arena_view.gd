class_name ArenaView
extends Node3D
## The floating island: tiles grouped by ring so sudden death can drop them, plus sky.

var rings: Array[Node3D] = []
var _fallen := 0
var _t := 0.0

func setup(arena: Arena) -> void:
	for r in Arena.RINGS:
		var n := Node3D.new()
		add_child(n)
		rings.append(n)
		for shade in 2:
			var spots: Array[Vector3] = []
			for ix in int(Arena.HALF.x):
				for iz in int(Arena.HALF.y):
					var p := Vector3(-Arena.HALF.x + 1 + ix * 2, 0, -Arena.HALF.y + 1 + iz * 2)
					if Arena.ring_of(p.x, p.z) == r and (ix + iz) % 2 == shade:
						spots.append(p)
			_tiles(n, spots, Color("#dcb277") if shade == 0 else Color("#cc9c62"), MeshKit.box(Vector3(1.96, 0.5, 1.96)), -0.25)
			_tiles(n, spots, Color("#a8694a"), MeshKit.box(Vector3(2.0, 0.9 + r * 0.7, 2.0)), -0.5 - r * 0.35)
	for b in arena.blocks:
		var n := rings[Arena.ring_of(b.c.x, b.c.y)]
		MeshKit.add(n, MeshKit.box(Vector3(b.h.x * 2, b.top - 0.1, b.h.y * 2)), MeshKit.mat(Color("#3f8f78")), Vector3(b.c.x, (b.top - 0.1) * 0.5, b.c.y))
		MeshKit.add(n, MeshKit.box(Vector3(b.h.x * 2 + 0.1, 0.16, b.h.y * 2 + 0.1)), MeshKit.mat(Color("#63b98a")), Vector3(b.c.x, b.top - 0.08, b.c.y))
	_sky()

func _tiles(parent: Node3D, spots: Array[Vector3], c: Color, mesh: BoxMesh, y: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i] + Vector3(0, y, 0)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m: StandardMaterial3D = MeshKit.mat(c).duplicate()
	n.material_override = m
	parent.add_child(n)

func _sky() -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#2a6fb0")
	sky.sky_horizon_color = Color("#a9dcf0")
	sky.ground_bottom_color = Color("#2f7fae")
	sky.ground_horizon_color = Color("#a9dcf0")
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bcd6ff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.05, 0.55, 0)
	sun.light_color = Color("#fff0d6")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var cloud := MeshKit.mat(Color("#dcecf7"), 1.0, 0.12)
	for i in 16:
		var a := TAU * i / 16.0
		var c := Vector3(cos(a) * rng.randf_range(20, 32), rng.randf_range(-16, -11), sin(a) * rng.randf_range(15, 26))
		for k in 3:
			var n := MeshKit.add(self, MeshKit.ball(1.0, 10), cloud, c + Vector3(k * 2.0 - 2.0, rng.randf() * 0.5, rng.randf() * 1.5), Vector3.ZERO, Vector3(2.4, 1.1, 1.7) * rng.randf_range(0.7, 1.2))
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func render(arena: Arena, dt: float) -> void:
	_t += dt
	for r in rings.size():
		var n := rings[r]
		if r < arena.rings_gone:
			n.position.y -= dt * (3.0 + absf(n.position.y) * 2.5)
			n.position.x = 0.0
			n.visible = n.position.y > -45.0
		elif r == arena.warn_ring:
			n.position = Vector3(sin(_t * 47.0) * 0.05, -absf(sin(_t * 31.0)) * 0.07, 0)
			_tint(n, Color("#f0442c") if fmod(_t, 0.4) < 0.2 else Color("#e8a070"))
		if r < arena.rings_gone and _fallen <= r:
			_fallen = r + 1

func _tint(n: Node3D, c: Color) -> void:
	for k in n.get_children():
		if k is MultiMeshInstance3D and k.multimesh.mesh.size.y < 0.6:
			k.material_override.albedo_color = c
