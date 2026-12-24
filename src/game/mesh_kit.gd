class_name MeshKit
## Small helpers for building low-poly models in code. Materials are cached by colour.

static var _mats := {}
static var _shadow: StandardMaterial3D

static func mat(c: Color, rough := 0.85, glow := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), rough, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]

static func add(parent: Node3D, mesh: Mesh, m: Material, p := Vector3.ZERO, rot := Vector3.ZERO, s := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = p
	n.rotation = rot
	n.scale = s
	parent.add_child(n)
	return n

static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

static func ball(r: float, seg := 16) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = seg / 2
	return m

static func tube(top: float, bottom: float, h: float, seg := 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m

static func capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 16
	m.rings = 4
	return m

## Soft round shadow drawn on the floor, so height is always readable.
static func blob(parent: Node3D, r: float) -> MeshInstance3D:
	if _shadow == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.38), Color(0, 0, 0, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_shadow = StandardMaterial3D.new()
		_shadow.albedo_texture = t
		_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var q := PlaneMesh.new()
	q.size = Vector2(r, r) * 2.0
	var n := add(parent, q, _shadow)
	n.top_level = true
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func place_blob(b: MeshInstance3D, p: Vector3, arena: Arena) -> void:
	var fy := arena.floor_y(p.x, p.z, p.y + 0.1)
	b.visible = fy > Arena.NO_FLOOR and p.y > fy - 0.5
	b.global_position = Vector3(p.x, fy + 0.03, p.z)
	b.scale = Vector3.ONE * clampf(1.0 - (p.y - fy) * 0.07, 0.45, 1.0)
