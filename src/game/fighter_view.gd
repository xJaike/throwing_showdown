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
var stars: Array[MeshInstance3D] = []
var _squash := 0.0
var _was_grounded := true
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
	var skin := MeshKit.mat(Color(Look.SKIN_COLORS[f.look[3]]), 0.35 if f.look[3] == 7 else 0.8)
	MeshKit.add(body, MeshKit.capsule(0.4, 1.0), main, Vector3(0, 0.68, 0))
	MeshKit.add(body, MeshKit.tube(0.415, 0.415, 0.12), dark, Vector3(0, 0.55, 0))
	MeshKit.add(body, MeshKit.ball(0.4), skin, Vector3(0, 1.32, 0))
	for z in [-0.15, 0.15]:
		hands.append(MeshKit.add(body, MeshKit.ball(0.17, 12), skin, Vector3(0.15, 0.8, signf(z) * 0.52)))
		feet.append(MeshKit.add(body, MeshKit.ball(0.19, 12), dark, Vector3(0.05, 0.12, signf(z) * 0.2), Vector3.ZERO, Vector3(1.35, 0.7, 1)))
	_face_parts(f.look[1], skin)
	_hat(f.look[0], main, dark)
	_back(f.look[2], main, dark)
	for i in 3:
		stars.append(MeshKit.add(self, MeshKit.ball(0.1, 6), MeshKit.mat(Color("#ffe14a"), 1.0, 1.5)))
		stars[i].visible = false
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
	match kind:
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

		8:  # halo
			var t := TorusMesh.new()
			t.inner_radius = 0.27
			t.outer_radius = 0.36
			MeshKit.add(h, t, MeshKit.mat(Color("#ffe98a"), 0.4, 1.2), Vector3(0, 0.38, 0))
		9:  # pirate
			var black := MeshKit.mat(Color("#23233a"))
			MeshKit.add(h, MeshKit.ball(0.42), black, Vector3(0, -0.08, 0), Vector3.ZERO, Vector3(1, 0.8, 1))
			for z in [-1, 1]:
				MeshKit.add(h, MeshKit.box(Vector3(0.1, 0.3, 0.55)), black, Vector3(0.12, 0.08, z * 0.28), Vector3(z * 0.35, 0, -0.2))
			MeshKit.add(h, MeshKit.ball(0.1, 10), white, Vector3(0.22, 0.12, 0))
		10:  # chef
			MeshKit.add(h, MeshKit.tube(0.33, 0.33, 0.25), white, Vector3(0, 0.1, 0))
			for i in 4:
				MeshKit.add(h, MeshKit.ball(0.23, 12), white, Vector3(cos(i * PI / 2) * 0.17, 0.32, sin(i * PI / 2) * 0.17))
		11:  # headphones
			var band := TorusMesh.new()
			band.inner_radius = 0.39
			band.outer_radius = 0.46
			MeshKit.add(h, band, dark, Vector3(0, -0.28, 0), Vector3(0, 0, PI / 2))
			for z in [-0.42, 0.42]:
				MeshKit.add(h, MeshKit.tube(0.17, 0.17, 0.14), main, Vector3(0, -0.28, z), Vector3(PI / 2, 0, 0))

func _face_parts(kind: int, skin: Material) -> void:
	var ink := MeshKit.mat(Color("#1b1b28"), 0.3)
	var white := MeshKit.mat(Color("#ffffff"), 0.4)
	var eye := func(z: float, size: Vector3, m: Material = ink, x := 0.35, y := 1.36):
		MeshKit.add(body, MeshKit.ball(0.085, 10), m, Vector3(x, y, z), Vector3.ZERO, size)
	match kind:
		4:  # shades
			MeshKit.add(body, MeshKit.box(Vector3(0.1, 0.17, 0.62)), ink, Vector3(0.36, 1.37, 0))
			return
		5:  # cyclops
			eye.call(0.0, Vector3(1.0, 2.2, 2.2), white, 0.32)
			eye.call(0.0, Vector3(0.8, 1.2, 1.2), ink, 0.38)
			return
	for z in [-0.15, 0.15]:
		match kind:
			1:  # angry
				eye.call(z, Vector3(0.6, 1.1, 1))
				MeshKit.add(body, MeshKit.box(Vector3(0.06, 0.06, 0.24)), ink, Vector3(0.38, 1.5, z), Vector3(-signf(z) * 0.5, 0, 0))
			2:  # happy: raised curves
				MeshKit.add(body, MeshKit.box(Vector3(0.05, 0.05, 0.13)), ink, Vector3(0.39, 1.38, z - 0.045), Vector3(-0.7, 0, 0))
				MeshKit.add(body, MeshKit.box(Vector3(0.05, 0.05, 0.13)), ink, Vector3(0.39, 1.38, z + 0.045), Vector3(0.7, 0, 0))
			3:  # sleepy
				eye.call(z, Vector3(0.6, 1.2, 1))
				MeshKit.add(body, MeshKit.ball(0.1, 10), skin, Vector3(0.35, 1.43, z), Vector3.ZERO, Vector3(0.8, 0.9, 1.2))
			6:  # wide-eyed
				eye.call(z, Vector3(0.8, 1.8, 1.6), white, 0.33)
				eye.call(z, Vector3(0.6, 0.8, 0.8), ink, 0.39)
			_:
				eye.call(z, Vector3(0.6, 1.3, 1))

func _back(kind: int, main: Material, dark: Material) -> void:
	var white := MeshKit.mat(Color("#fff6e6"))
	match kind:
		1:  # cape
			MeshKit.add(body, MeshKit.box(Vector3(0.06, 0.85, 0.72)), dark, Vector3(-0.5, 0.68, 0), Vector3(0, 0, -0.22))
		2:  # backpack
			MeshKit.add(body, MeshKit.box(Vector3(0.3, 0.5, 0.5)), dark, Vector3(-0.48, 0.78, 0))
			MeshKit.add(body, MeshKit.box(Vector3(0.12, 0.22, 0.36)), main, Vector3(-0.66, 0.68, 0))
		3:  # wings
			for z in [-1, 1]:
				MeshKit.add(body, MeshKit.ball(0.3, 10), white, Vector3(-0.5, 1.0, z * 0.36), Vector3(z * 0.7, 0, 0.3), Vector3(0.25, 1.5, 0.75))
				MeshKit.add(body, MeshKit.ball(0.2, 10), white, Vector3(-0.48, 0.72, z * 0.32), Vector3(z * 1.0, 0, 0.3), Vector3(0.25, 1.4, 0.75))
		4:  # jetpack
			for z in [-0.17, 0.17]:
				MeshKit.add(body, MeshKit.capsule(0.15, 0.6), MeshKit.mat(Color("#c3ccd8"), 0.3), Vector3(-0.5, 0.8, z))
				MeshKit.add(body, MeshKit.tube(0.08, 0.14, 0.14), MeshKit.mat(Color("#ff8a2b"), 0.5), Vector3(-0.5, 0.45, z))
		5:  # shell
			MeshKit.add(body, MeshKit.ball(0.45), MeshKit.mat(Color("#4f9a5b")), Vector3(-0.22, 0.75, 0), Vector3.ZERO, Vector3(0.95, 1.1, 1.05))
			MeshKit.add(body, MeshKit.tube(0.44, 0.44, 0.08), white, Vector3(-0.2, 0.75, 0), Vector3(0, 0, PI / 2), Vector3(1.1, 1, 1.05))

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
	var lift := absf(sin(phase)) * 0.09 * run
	var squat := 0.0
	_swing = move_toward(_swing, 0.0, dt * 2.6)
	if f.grounded and not _was_grounded:
		_squash = 1.0
	_was_grounded = f.grounded
	_squash = move_toward(_squash, 0.0, dt * 5.0)
	var carrying := f.held_item >= 0 or f.held_fighter >= 0
	var p := f.act_progress()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var s := sin(phase + i * PI)
		var hand := Vector3(0.12 + s * 0.3 * run, 0.8 + 0.03 * sin(_t * 2.5), side * 0.52)
		if f.act == Fighter.REACH:          # lunge: arms sweep down and forward
			hand = hand.lerp(Vector3(0.85, 0.55, side * 0.3), sin(p * PI * 0.5))
		elif f.act == Fighter.LIFT:         # heave from the floor to overhead
			hand = Vector3(lerpf(0.8, 0.02, f.lifted()), lerpf(0.35, 1.72, f.lifted()), side * 0.38)
		elif f.act == Fighter.WINDUP:       # lean back with the load
			hand = Vector3(lerpf(0.02, -0.35, p), 1.7, side * 0.36)
		elif f.act == Fighter.MISS:         # stumble with empty hands
			hand = Vector3(0.6 - p * 0.4, 0.5 + p * 0.3, side * (0.25 + p * 0.25))
		elif carrying:
			hand = Vector3(0.02, 1.72 + 0.03 * sin(phase * 0.5) * run, side * 0.38)
		elif f.held_by >= 0 or f.thrown or not f.grounded:
			hand = Vector3(0.1, 1.15 + sin(_t * 28.0 + i * PI) * (0.3 if f.held_by >= 0 or f.thrown else 0.06), side * 0.62)
		elif _swing > 0.0:                  # follow through after a throw
			hand = hand.lerp(Vector3(0.8, 0.75, side * 0.25), sin(_swing * PI * 0.5))
		hands[i].position = hands[i].position.lerp(hand, 1.0 - exp(-22.0 * dt))
		feet[i].position = Vector3(0.05 - s * 0.28 * run, 0.12 + maxf(0.0, cos(phase + i * PI)) * 0.16 * run, side * 0.2)
	match f.act:
		Fighter.REACH:
			tilt.z = -0.6 * sin(p * PI * 0.5)
			squat = 0.14 * sin(p * PI * 0.5)
		Fighter.LIFT:
			tilt.z = lerpf(-0.55, 0.12, f.lifted())
			squat = 0.18 * (1.0 - f.lifted())
		Fighter.WINDUP:
			tilt.z = 0.42 * p
			squat = 0.08 * p
		Fighter.MISS:
			tilt.z = -0.45 * (1.0 - p)
		_:
			if _swing > 0.0:
				tilt.z = -0.5 * sin(_swing * PI * 0.5)
	body.position = Vector3(0, lift, 0)
	var breathe := 0.012 * sin(_t * 2.5)
	var flatten := squat + 0.2 * sin(_squash * PI)
	body.scale = Vector3(1.0 + flatten * 0.5, 1.0 - flatten + breathe, 1.0 + flatten * 0.5)
	if f.held_by >= 0:
		tilt = Vector3(PI * 0.5 + sin(_t * 24.0) * 0.15, 0, 0)
		body.position = Vector3(0, 0.3, 0.7)
	elif f.thrown:
		tilt = Vector3(0, 0, -_t * 11.0)
	elif f.stun_t > 0.0:
		tilt = Vector3(0, 0, 1.25)
		body.position.y = 0.2
	for i in 3:
		stars[i].visible = f.stun_t > 0.0 and f.held_by < 0
		stars[i].position = Vector3(cos(_t * 7.0 + i * TAU / 3) * 0.45, 1.35, sin(_t * 7.0 + i * TAU / 3) * 0.45)
	if f.thrown:
		body.rotation = tilt
	else:
		body.rotation = Vector3(lerp_angle(body.rotation.x, tilt.x, 1.0 - exp(-20.0 * dt)), 0, lerp_angle(body.rotation.z, tilt.z, 1.0 - exp(-20.0 * dt)))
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
