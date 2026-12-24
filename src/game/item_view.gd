class_name ItemView
extends Node3D
## Draws one throwable object.

var it: Item
var model := Node3D.new()
var blob: MeshInstance3D
var _spark: MeshInstance3D
var _aura: MeshInstance3D
var _aura_mod := -1
var _prev := Vector3.ZERO
var _now := Vector3.ZERO
var _t := 0.0

func setup(item: Item) -> void:
	it = item
	_prev = it.pos
	_now = it.pos
	add_child(model)
	var r := it.radius()
	match it.kind:
		Item.STONE:
			var m := MeshKit.ball(r * 1.15, 7)
			MeshKit.add(model, m, MeshKit.mat(Color("#8d97a8"), 1.0), Vector3.ZERO, Vector3(0.3, it.id, 0.2), Vector3(1.1, 0.9, 1))
		Item.BOX:
			MeshKit.add(model, MeshKit.box(Vector3.ONE * r * 1.75), MeshKit.mat(Color("#c98a4b")))
			for a in 2:
				for s in [-1, 1]:
					var o: Vector3 = Vector3(s * r * 0.72, 0, 0) if a == 0 else Vector3(0, s * r * 0.72, 0)
					var size := Vector3(r * 0.35, r * 1.86, r * 1.86) if a == 0 else Vector3(r * 1.86, r * 0.35, r * 1.86)
					MeshKit.add(model, MeshKit.box(size), MeshKit.mat(Color("#94602e")), o)
		Item.BARREL:
			MeshKit.add(model, MeshKit.tube(r * 0.82, r * 0.82, r * 2.1), MeshKit.mat(Color("#3d8f7f"), 0.5))
			MeshKit.add(model, MeshKit.tube(r * 0.95, r * 0.95, r * 1.2), MeshKit.mat(Color("#4aa996"), 0.5))
			for y in [-0.62, 0.62]:
				MeshKit.add(model, MeshKit.tube(r * 0.98, r * 0.98, r * 0.16), MeshKit.mat(Color("#f4d35e"), 0.4), Vector3(0, y * r, 0))
		Item.ROCKET:
			MeshKit.add(model, MeshKit.tube(r * 0.6, r * 0.6, 0.85), MeshKit.mat(Color("#f3f0ea"), 0.4), Vector3.ZERO, Vector3(0, 0, -PI / 2))
			MeshKit.add(model, MeshKit.tube(0.0, r * 0.62, 0.4), MeshKit.mat(Color("#e8443a"), 0.4), Vector3(0.62, 0, 0), Vector3(0, 0, -PI / 2))
			for i in 4:
				MeshKit.add(model, MeshKit.box(Vector3(0.28, 0.3, 0.04)), MeshKit.mat(Color("#e8443a"), 0.4), Vector3(-0.36, cos(i * PI / 2) * 0.24, sin(i * PI / 2) * 0.24), Vector3(i * PI / 2, 0, 0))
			_spark = MeshKit.add(model, MeshKit.tube(0.14, 0.0, 0.5), MeshKit.mat(Color("#ffb52e"), 1.0, 3.0), Vector3(-0.66, 0, 0), Vector3(0, 0, -PI / 2))
			_spark.visible = false
		Item.BOMB:
			MeshKit.add(model, MeshKit.ball(r), MeshKit.mat(Color("#2b2d42"), 0.35))
			MeshKit.add(model, MeshKit.tube(0.1, 0.12, 0.12, 10), MeshKit.mat(Color("#8d99ae")), Vector3(0, r, 0))
			_spark = MeshKit.add(model, MeshKit.ball(0.12, 8), MeshKit.mat(Color("#ffb52e"), 1.0, 4.0), Vector3(0, r + 0.16, 0))
			_spark.visible = false
	blob = MeshKit.blob(self, r * 1.25)
	_aura = MeshKit.add(self, MeshKit.ball(r * 1.7, 14), null)
	_aura.visible = false
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func tick() -> void:
	_prev = _now
	_now = it.pos
	if _prev.distance_to(_now) > 3.0:
		_prev = _now

func render(alpha: float, dt: float, arena: Arena, holder: FighterView) -> void:
	_t += dt
	if it.state == Item.HELD and holder:
		position = holder.position + holder.f.carry_point(Tuning.CARRY_Y + it.radius()) - holder.f.pos
		rotation.y = holder.rotation.y
	else:
		position = _prev.lerp(_now, alpha)
	var speed := it.vel.length()
	if it.kind == Item.ROCKET:
		if it.state == Item.FLYING and speed > 0.5:
			rotation = Vector3(0, -Vector2(it.vel.x, it.vel.z).angle(), 0)
		_spark.visible = it.state == Item.FLYING
		_spark.scale = Vector3(1, randf_range(0.7, 1.4), 1)
	elif it.kind == Item.BARREL and it.state == Item.FLYING:
		var dir := Vector3(it.vel.x, 0, it.vel.z)
		if dir.length() > 0.5:
			rotation = Vector3(0, -Vector2(dir.x, dir.z).angle(), 0)
			model.rotation = Vector3(PI / 2, 0, 0).lerp(Vector3(PI / 2, 0, 0), 1.0)
			model.rotate_object_local(Vector3.UP, -_t * 14.0)
	elif it.state == Item.FLYING:
		model.rotate(Vector3(0.4, 0.2, 1).normalized(), -dt * 11.0)
	elif it.state == Item.HELD:
		model.rotation = Vector3.ZERO
	elif it.kind == Item.BARREL:
		model.rotation.x = lerp_angle(model.rotation.x, 0.0, 0.2)
	if it.kind == Item.BOMB:
		var lit := it.fuse >= 0.0
		_spark.visible = lit
		if lit:
			var rate := 5.0 + (Tuning.BOMB_FUSE - it.fuse) * 7.0
			model.scale = Vector3.ONE * (1.0 + 0.16 * absf(sin(_t * rate)))
			_spark.scale = Vector3.ONE * randf_range(0.7, 1.5)
	_aura.visible = it.mod >= 0
	if it.mod != _aura_mod and it.mod >= 0:
		_aura.material_override = MeshKit.mat(Color(Powers.color(it.mod), 0.45), 1.0, 1.4)
	_aura_mod = it.mod
	MeshKit.place_blob(blob, position - Vector3(0, it.radius(), 0), arena)
	blob.visible = blob.visible and it.state != Item.HELD
