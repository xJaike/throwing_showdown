class_name Match
extends Node3D
## Runs a match: steps the simulation, moves the views and reacts to events.

var sim: MatchSim
var my_id := 0
var bots := {}
var fighter_views: Array[FighterView] = []
var item_views := {}
var arena_view := ArenaView.new()
var cam := CameraRig.new()
var fx := Fx.new()
var hud := Hud.new()
var input := InputCtrl.new()
var layer := CanvasLayer.new()
var _overlay: Control
var _over_t := -1.0
var net: NetSession
var _online := false            # stays true after net is freed
var replica: Replica            # clients only
var predictor: Predictor
var _late: Array = []           # [tick, event] waiting for the delayed view to catch up
var _wait := 0.0
var _autopilot: Bot
var _acts: Array = []           # each fighter's last action, to hear new ones start
var _count := 0
var _spikes := {}               # spike kind -> last state

func _ready() -> void:
	sim = MatchSim.create(Game.roster, Game.match_seed, Game.match_stage)
	my_id = Game.my_id
	if Game.has_meta("start_time"):          # screenshots of late-match moments
		sim.time = Game.get_meta("start_time")
		sim.countdown = 0.0
	for f in sim.fighters:
		if f.is_bot:
			bots[f.id] = Bot.new(Game.match_seed + f.id * 7919)
	add_child(arena_view)
	arena_view.setup(sim.arena)
	add_child(cam)
	cam.bounds = sim.arena.full
	add_child(fx)
	for f in sim.fighters:
		var v := FighterView.new()
		add_child(v)
		v.setup(f, f.id == my_id)
		fighter_views.append(v)
	add_child(layer)
	layer.add_child(hud)
	layer.add_child(input)
	hud.sim = sim
	hud.my_id = my_id
	hud.cam = cam
	hud.views = fighter_views
	hud.input = input
	input.pause_pressed.connect(open_pause)
	_acts.resize(sim.fighters.size())
	_acts.fill(Fighter.IDLE)
	cam.shake_scale = Prefs.SHAKE_SCALE[Game.settings.shake]
	Game.apply_settings()
	Sfx.music("battle")
	_sync_items()
	_frame(0.0, true)
	net = Game.net
	_online = net != null
	if net and not net.host:
		replica = Replica.new()
		predictor = Predictor.new()
		bots.clear()
	if Game.has_meta("autopilot"):          # network tests play themselves
		_autopilot = Bot.new(int(Game.get_meta("autopilot")))
	if net:
		net.match_ready(self)

func _physics_process(_dt: float) -> void:
	var dt := Tuning.TICK
	if _online and (not is_instance_valid(net) or net.ended):
		set_physics_process(false)      # left or lost the host; the menu is loading
		return
	var mine := input.poll()
	if _autopilot:
		mine = _autopilot.think(sim, sim.fighters[my_id], dt)
	if replica:
		_client_tick(mine, dt)
	else:
		_host_tick(mine, dt)
	_listen()
	for v in fighter_views:
		v.tick()
	_sync_items()
	for id in item_views:
		item_views[id].tick()
	if _over_t > 0.0:
		_over_t -= dt
		if _over_t <= 0.0:
			_show_results()

func _ear() -> Vector3:
	var me := sim.fighters[my_id]
	return cam._target if me.out else me.pos

func _hear(sound: String, p: Vector3, db := 0.0) -> void:
	Sfx.play(sound, db + Sounds.falloff(p.distance_to(_ear())))

## Sounds that follow from the state rather than from an event.
func _listen() -> void:
	for f in sim.fighters:
		if f.act != _acts[f.id]:
			_acts[f.id] = f.act
			if f.act == Fighter.REACH or f.act == Fighter.WINDUP:
				_hear("reach" if f.act == Fighter.REACH else "windup", f.pos, -8.0)
	var n := ceili(sim.countdown)
	if n != _count:
		_count = n
		if n > 0 and n <= 3:
			Sfx.play("count", -4.0, 0.0)
	for k in arena_view.spike_spots:
		var st := Arena.spike_state(k, sim.time)
		if st == 2 and _spikes.get(k, 0) != 2:
			var near := INF
			for p in arena_view.spike_spots[k]:
				near = minf(near, p.distance_to(_ear()))
			Sfx.play("spikes", -6.0 + Sounds.falloff(near))
		_spikes[k] = st

func _event_place(e: Dictionary) -> Vector3:
	if e.has("p"):
		return e.p
	return sim.fighters[e.id].pos if e.has("id") else _ear()

func _host_tick(mine: Dictionary, dt: float) -> void:
	if net and not net.everyone_loaded() and _wait < 6.0:
		_wait += dt         # slow phones get a moment to load before the countdown
		return
	var inputs := {}
	for id in bots:
		inputs[id] = bots[id].think(sim, sim.fighters[id], dt)
	if not bots.has(my_id):
		inputs[my_id] = mine
	if net:
		net.host_inputs(inputs)
	var events := sim.step(inputs, dt)
	if net:
		net.host_send(sim, events)
	for e in events:
		_on_event(e)

func _client_tick(mine: Dictionary, dt: float) -> void:
	var me := sim.fighters[my_id]
	if replica.latest.is_empty():
		return
	replica.advance(sim, my_id)
	if sim.countdown > 0.0:
		mine = {}
	net.send_input(predictor.step(me, mine, sim.arena, dt))
	fighter_views[my_id].offset = predictor.error
	sim._carry()
	var due := _late.filter(func(x): return x[0] <= replica.render_tick)
	_late = _late.filter(func(x): return x[0] > replica.render_tick)
	for x in due:
		_on_event(x[1])

func on_snapshot(ack: int, s: Dictionary) -> void:
	if s.is_empty() or s.fighters.size() != sim.fighters.size() or not replica.add(s):
		return
	var me := sim.fighters[my_id]
	var auth: Fighter = s.fighters[my_id]
	me.carry_mul = 1.0
	if auth.held_fighter >= 0:
		me.carry_mul = Tuning.CARRY_FIGHTER_SPEED
	for it in s.items:
		if it.id == auth.held_item:
			me.carry_mul = Tuning.ITEM_CARRY[it.kind]
	predictor.reconcile(me, auth, ack, sim.arena, Tuning.TICK)

func on_net_events(tick: int, events: Array) -> void:
	for e in events:
		if e is Dictionary and e.has("e"):
			if e.e in ["hit", "fall", "power", "blink", "respawn"] and e.get("id", -1) == my_id:
				_on_event(e)        # what happens to you should be felt immediately
			else:
				_late.append([tick, e])

func _sync_items() -> void:
	var seen := {}
	for it in sim.items:
		seen[it.id] = true
		if not item_views.has(it.id):
			var v := ItemView.new()
			add_child(v)
			v.setup(it)
			item_views[it.id] = v
	for id in item_views.keys():
		if not seen.has(id):
			item_views[id].queue_free()
			item_views.erase(id)

func _points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for f in sim.fighters:
		if f.active():
			out.append(f.pos)
	return out

## Your surroundings while you play; the whole arena when you are out or it is over.
func _frame(dt: float, snap := false) -> void:
	var me := sim.fighter(my_id)
	if me == null or me.out:
		cam.far_limit = 62.0
		cam.frame(_points(), dt, snap)
		return
	if not me.active():
		return
	cam.far_limit = 30.0
	var near: Array[Vector3] = [me.pos]
	for f in sim.fighters:
		if f != me and f.active() and f.pos.distance_to(me.pos) < 8.0:
			near.append(me.pos.lerp(f.pos, 0.8))
	near.append(me.pos + Vector3(me.vel.x, 0, me.vel.z) * 0.4)
	cam.frame(near, dt, snap)

func _process(dt: float) -> void:
	var a := Engine.get_physics_interpolation_fraction()
	for v in fighter_views:
		v.render(a, dt, sim.arena)
	for id in item_views:
		var it: Item = item_views[id].it
		item_views[id].render(a, dt, sim.arena, fighter_views[it.holder] if it.holder >= 0 else null)
	arena_view.render(sim.arena, sim.time, dt)
	_frame(dt)
	var me := sim.fighter(my_id)
	var holding := me != null and (me.held_item >= 0 or me.held_fighter >= 0)
	if holding != input.holding:
		input.holding = holding
		input.queue_redraw()
	if me:
		input.show_power(me.power, me.cool_t, me.armed)

func _name(id: int) -> String:
	return sim.fighters[id].name

func _color(id: int) -> Color:
	return UiKit.player_color(sim.fighters[id].color)

func _on_event(e: Dictionary) -> void:
	if Sounds.EVENTS.has(e.e):
		var s: Array = Sounds.EVENTS[e.e]
		if e.e in Sounds.GLOBAL:
			Sfx.play(s[0], s[1], 0.0)
		else:
			_hear(s[0], _event_place(e), s[1])
	match e.e:
		"go":
			hud.say("THROW!", 0.9)
		"throw":
			fighter_views[e.id].swing()
			if e.id == my_id:
				Game.vibrate(25, 0.3)
		"pickup", "grab_fighter":
			if e.id == my_id:
				Game.vibrate(20, 0.25)
		"hit":
			hud.hit(e.id)
			fx.burst(e.p, _color(e.id), 10 + int(e.dmg * 0.5))
			cam.shake(0.25 + e.dmg * 0.012)
			if e.id == my_id:
				Game.vibrate(60, 0.6)
		"explode":
			fx.explosion(e.p, e.r)
			cam.shake(0.6)
		"break":
			fx.burst(e.p, Color("#c98a4b"), 16, 7.0, 0.22)
		"burn":
			fx.burst(e.p + Vector3(0, 0.3, 0), Color("#ff7a20"), 18, 7.0, 0.18)
		"bolt":
			fx.bolt(e.p)
			cam.shake(0.3)
		"land":
			fx.burst(e.p, Color("#f2e3c4"), 4, 2.5, 0.12)
		"escape":
			fx.ring(sim.fighters[e.id].pos, 1.6, Color(1, 1, 1, 0.8))
		"fall":
			hud.hit(e.id)
			if e.id == my_id:
				Game.vibrate(120, 0.8)
		"power":
			var pw: int = sim.fighters[e.id].power
			if pw in Powers.THROWS:
				fx.ring(sim.fighters[e.id].pos + Vector3(0, 1.8, 0), 1.0, Powers.color(pw))
		"blink":
			fx.burst(e.from + Vector3(0, 0.8, 0), Powers.color(Powers.BLINK), 14, 5.0)
			fx.burst(e.p + Vector3(0, 0.8, 0), Powers.color(Powers.BLINK), 14, 5.0)
		"quake":
			fx.ring(e.p + Vector3(0, 0.15, 0), Tuning.QUAKE_REACH, Powers.color(Powers.QUAKE))
			fx.burst(e.p, Color("#cc9c62"), 20, 8.0, 0.2)
			cam.shake(0.6)
		"recoil":
			fx.ring(e.p + Vector3(0, 0.8, 0), Tuning.RECOIL_REACH, Powers.color(Powers.POWER))
			cam.shake(0.35)
		"bounce", "catch":
			fx.ring(e.p + Vector3(0, 0.6, 0), 1.4, Powers.color(Powers.SHIELD if e.e == "bounce" else Powers.CATCH))
		"respawn":
			fx.ring(sim.fighters[e.id].pos - Vector3(0, Tuning.RESPAWN_HEIGHT - 0.1, 0), 1.6, _color(e.id))
		"ko":
			fx.burst(e.p.max(Vector3(-99, 0, -99)), _color(e.id), 30, 10.0, 0.26)
			if e.by >= 0 and e.by != e.id:
				hud.feed("%s knocked out %s" % [_name(e.by), _name(e.id)], _color(e.by).lightened(0.35))
			else:
				hud.feed("%s is out" % _name(e.id), _color(e.id).lightened(0.35))
		"warn_ring":
			hud.say("SUDDEN DEATH!" if e.n == 0 else "FLOOR FALLING!", 1.6)
			Sfx.hurry()
		"ring":
			cam.shake(0.8)
		"over":
			hud.say("DRAW!" if e.winner < 0 else "%s WINS!" % _name(e.winner), 3.0)
			_over_t = 2.6

# ------------------------------------------------------------------ overlays

func _panel(title: String, color := UiKit.TEXT) -> VBoxContainer:
	if _overlay:
		_overlay.queue_free()
	input.set_enabled(false)
	_overlay = Control.new()
	_overlay.theme = UiKit.theme()
	layer.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.14, 0.55)
	_overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c := CenterContainer.new()
	_overlay.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	c.add_child(p)
	var box := VBoxContainer.new()
	p.add_child(box)
	var t := UiKit.title(title, 56, color)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	return box

func open_pause() -> void:
	if _overlay or sim.over:
		return
	get_viewport().set_input_as_handled()      # or this same Esc press would close it again
	var box := _panel("MENU")
	var b := UiKit.button("Keep playing", close_overlay, 32, 420)
	box.add_child(b)
	box.add_child(UiKit.button("Settings", _open_settings, 32, 420))
	box.add_child(UiKit.button("Leave match", _leave, 32, 420))
	b.grab_focus()

func _open_settings() -> void:
	var box := _panel("")
	var holder := box.get_parent().get_parent()
	box.get_parent().queue_free()
	holder.add_child(SettingsPanel.make(close_overlay))

func close_overlay() -> void:
	cam.shake_scale = Prefs.SHAKE_SCALE[Game.settings.shake]
	if _overlay:
		_overlay.queue_free()
		_overlay = null
	input.set_enabled(true)

func _show_results() -> void:
	var w := sim.winner
	hud.say("", 0.0)
	var box := _panel("DRAW!" if w < 0 else "%s WINS!" % _name(w), UiKit.TEXT if w < 0 else _color(w).lightened(0.25))
	var order := sim.fighters.duplicate()
	order.sort_custom(func(a, b): return a.id == w if (a.id == w) != (b.id == w) else a.kos > b.kos)
	for f in order:
		var row := HBoxContainer.new()
		var chip := ColorRect.new()
		chip.color = _color(f.id)
		chip.custom_minimum_size = Vector2(10, 30)
		row.add_child(chip)
		var n := UiKit.label(f.name, 26)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(UiKit.label("%d KO%s" % [f.kos, "" if f.kos == 1 else "s"], 26, UiKit.MUTED))
		box.add_child(row)
	var b: Button
	if net and not net.host:
		var l := UiKit.label("Waiting for the host...", 26, UiKit.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		b = UiKit.button("Leave", _leave, 30, 420)
		box.add_child(b)
	else:
		b = UiKit.big_button("REMATCH", net.back_to_lobby if net else Game.goto.bind("res://scenes/lobby.tscn"))
		box.add_child(b)
		box.add_child(UiKit.button("Main menu", _leave, 30, 420))
	b.grab_focus()

func _leave() -> void:
	if Game.net:
		Game.net.leave()
	Game.goto("res://scenes/menu.tscn")

func _unhandled_input(e: InputEvent) -> void:
	if _overlay and not sim.over and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_overlay()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _overlay and not sim.over:
			close_overlay()
		else:
			open_pause()
