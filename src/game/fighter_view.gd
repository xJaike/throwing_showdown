class_name FighterView
extends Node3D
## Draws one fighter: a round little brawler with floating hands and a distinct hat.

var f: Fighter
var body := Node3D.new()
var hands: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var blob: MeshInstance3D
var bubble: MeshInstance3D
var ring: MeshInstance3D
var offset := Vector3.ZERO      # network correction being eased away
var frost: MeshInstance3D
var glow: Array[MeshInstance3D] = []
var _t := 0.0
var _swing := 0.0
var _prev := Vector3.ZERO
var _now := Vector3.ZERO
var _face := 0.0

func setup(fighter: Fighter, is_me: bool) -> void:
	f = fighter
	_prev = f.pos
	_now = f.pos
	_face = f.facing
	add_child(body)
	var c := UiKit.player_color(f.color)
	var main := MeshKit.mat(c, 0.6)
	var dark := MeshKit.mat(c.darkened(0.45), 0.8)
	var skin := MeshKit.mat(Color("#ffdcb8"), 0.8)
	MeshKit.add(body, MeshKit.capsule(0.4, 1.0), main, Vector3(0, 0.68, 0))
	MeshKit.add(body, MeshKit.tube(0.415, 0.415, 0.12), dark, Vector3(0, 0.55, 0))
	MeshKit.add(body, MeshKit.ball(0.4), skin, Vector3(0, 1.32, 0))
	for z in [-0.15, 0.15]:
		MeshKit.add(body, MeshKit.ball(0.085, 10), MeshKit.mat(Color("#1b1b28"), 0.3), Vector3(0.35, 1.36, z), Vector3.ZERO, Vector3(0.6, 1.3, 1))
		hands.append(MeshKit.add(body, MeshKit.ball(0.17, 12), skin, Vector3(0.15, 0.8, signf(z) * 0.52)))
		feet.append(MeshKit.add(body, MeshKit.ball(0.19, 12), dark, Vector3(0.05, 0.12, signf(z) * 0.2), Vector3.ZERO, Vector3(1.35, 0.7, 1)))
	_hat(f.color, main, dark)
	blob = MeshKit.blob(self, 0.62)
	bubble = MeshKit.add(self, MeshKit.ball(1.15, 24), MeshKit.mat(Color(0.7, 0.92, 1.0, 0.28), 0.1, 0.4), Vector3(0, 0.95, 0))
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.visible = false
	frost = MeshKit.add(self, MeshKit.tube(0.42, 0.62, 0.5, 7), MeshKit.mat(Color(0.6, 0.9, 1.0, 0.65), 0.1, 0.3), Vector3(0, 0.25, 0))
	frost.visible = false
	if f.power >= 0:
		for h in hands:
			var g := MeshKit.add(h, MeshKit.ball(0.27, 12), MeshKit.mat(Color(Powers.color(f.power), 0.55), 1.0, 1.6))
			g.visible = false
			glow.append(g)
	if is_me:
		var t := TorusMesh.new()
		t.inner_radius = 0.66
		t.outer_radius = 0.78
		t.ring_segments = 6
		ring = MeshKit.add(self, t, MeshKit.mat(Color.WHITE, 1.0, 0.9), Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.25, 1))
		ring.top_level = true
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _hat(kind: int, main: Material, dark: Material) -> void:
	var h := Node3D.new()
	h.position = Vector3(-0.02, 1.62, 0)
	body.add_child(h)
	var gold := MeshKit.mat(Color("#ffe07a"), 0.35)
	var white := MeshKit.mat(Color("#fff6e6"))
	match posmod(kind, 8):
		0:  # cap
			MeshKit.add(h, MeshKit.ball(0.41), main, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3(1, 0.75, 1))
			MeshKit.add(h, MeshKit.tube(0.3, 0.3, 0.05), dark, Vector3(0.34, -0.08, 0))
		1:  # top hat
			MeshKit.add(h, MeshKit.tube(0.5, 0.5, 0.06), main, Vector3(0, 0.02, 0))
			MeshKit.add(h, MeshKit.tube(0.32, 0.28, 0.5), main, Vector3(0, 0.28, 0))
			MeshKit.add(h, MeshKit.tube(0.3, 0.3, 0.1), white, Vector3(0, 0.1, 0))
		2:  # crown
			MeshKit.add(h, MeshKit.tube(0.34, 0.3, 0.2), gold, Vector3(0, 0.08, 0))
			for i in 5:
				var a := TAU * i / 5.0
				MeshKit.add(h, MeshKit.tube(0.0, 0.1, 0.24, 6), gold, Vector3(cos(a) * 0.26, 0.28, sin(a) * 0.26))
		3:  # party cone
			MeshKit.add(h, MeshKit.tube(0.0, 0.32, 0.7), main, Vector3(0, 0.3, 0))
			MeshKit.add(h, MeshKit.ball(0.11, 10), white, Vector3(0, 0.68, 0))
		4:  # horns
			for z in [-1, 1]:
				MeshKit.add(h, MeshKit.tube(0.0, 0.12, 0.45, 8), white, Vector3(0, 0.1, z * 0.32), Vector3(z * 0.6, 0, 0))
			MeshKit.add(h, MeshKit.ball(0.42), main, Vector3(0, -0.16, 0), Vector3.ZERO, Vector3(1, 0.75, 1))
		5:  # mohawk
			for i in 4:
				MeshKit.add(h, MeshKit.box(Vector3(0.18, 0.34 - absf(i - 1.5) * 0.06, 0.09)), main, Vector3(0.24 - i * 0.17, 0.12 - absf(i - 1.4) * 0.05, 0))
		6:  # propeller beanie
			MeshKit.add(h, MeshKit.ball(0.41), main, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3(1, 0.75, 1))
			var p := MeshKit.add(h, MeshKit.box(Vector3(0.75, 0.03, 0.12)), gold, Vector3(0, 0.28, 0))
			p.name = "Prop"
			MeshKit.add(h, MeshKit.tube(0.03, 0.03, 0.16, 6), dark, Vector3(0, 0.22, 0))
		7:  # bunny ears
			for z in [-0.15, 0.15]:
				MeshKit.add(h, MeshKit.capsule(0.09, 0.65), main, Vector3(-0.05, 0.25, z), Vector3(z * 1.2, 0, 0.15))

func tick() -> void:
	_prev = _now
	_now = f.pos
	if _prev.distance_to(_now) > 3.0:       # respawn or blink: do not slide across
		_prev = _now

func swing() -> void:
	_swing = 1.0

func render(alpha: float, dt: float, arena: Arena) -> void:
	visible = f.active()
	if not visible:
		return
	_t += dt
	position = _prev.lerp(_now, alpha) + offset
	_face = lerp_angle(_face, f.facing, 1.0 - exp(-22.0 * dt))
	rotation.y = -_face
	var speed := Vector2(f.vel.x, f.vel.z).length()
	var run := clampf(speed / Tuning.RUN_SPEED, 0.0, 1.0) if f.grounded else 0.0
	var phase := _t * 15.0
	var tilt := Vector3(0, 0, -0.16 * run)
	body.position = Vector3(0, absf(sin(phase)) * 0.09 * run, 0)
	_swing = move_toward(_swing, 0.0, dt * 4.5)
	var carrying := f.held_item >= 0 or f.held_fighter >= 0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var s := sin(phase + i * PI)
		var hand := Vector3(0.12 + s * 0.3 * run, 0.8, side * 0.52)
		if carrying:
			hand = Vector3(0.02, 1.72, side * 0.38)
		elif f.held_by >= 0 or f.thrown or not f.grounded:
			hand = Vector3(0.1, 1.15 + sin(_t * 28.0 + i * PI) * (0.3 if f.held_by >= 0 or f.thrown else 0.06), side * 0.62)
		if _swing > 0.0:
			hand = hand.lerp(Vector3(0.75, 0.95, side * 0.25), sin(_swing * PI))
		hands[i].position = hands[i].position.lerp(hand, 1.0 - exp(-25.0 * dt))
		feet[i].position = Vector3(0.05 - s * 0.28 * run, 0.12 + maxf(0.0, cos(phase + i * PI)) * 0.16 * run, side * 0.2)
	if f.held_by >= 0:
		tilt = Vector3(PI * 0.5 + sin(_t * 24.0) * 0.15, 0, 0)
		body.position = Vector3(0, 0.3, 0.7)
	elif f.thrown:
		tilt = Vector3(0, 0, -_t * 13.0)
	elif f.stun_t > 0.0:
		tilt = Vector3(0, 0, 1.25)
		body.position.y = 0.2
	if f.thrown:
		body.rotation = tilt
	else:
		body.rotation = Vector3(lerp_angle(body.rotation.x, tilt.x, 0.3), 0, lerp_angle(body.rotation.z, tilt.z, 0.3))
	var prop := body.find_child("Prop", true, false) as Node3D
	if prop:
		prop.rotation.y += dt * (4.0 + speed * 3.0)
	var saved := f.protect_t > 0.0 and (f.protect_t > 0.6 or fmod(f.protect_t, 0.2) > 0.1)
	bubble.visible = saved or f.shield_t > 0.0 or f.catch_t > 0.0
	if bubble.visible:
		var bc := Powers.color(Powers.SHIELD) if f.shield_t > 0.0 else (Powers.color(Powers.CATCH) if f.catch_t > 0.0 else Color(0.7, 0.92, 1.0))
		bubble.material_override = MeshKit.mat(Color(bc, 0.45 if not saved else 0.28), 0.1, 0.5)
		bubble.scale = Vector3.ONE * (1.0 + 0.05 * sin(_t * 20.0))
	frost.visible = f.slow_t > 0.0
	for g in glow:
		g.visible = f.armed
		g.scale = Vector3.ONE * (1.0 + 0.2 * sin(_t * 16.0))
	body.visible = f.mercy_t <= 0.0 or f.mercy_t < 0.02 or fmod(f.mercy_t, 0.16) > 0.05 or f.held_by >= 0
	MeshKit.place_blob(blob, position, arena)
	if ring:
		ring.visible = blob.visible
		ring.global_position = blob.global_position + Vector3(0, 0.02, 0)
