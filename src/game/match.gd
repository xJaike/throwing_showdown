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

func _ready() -> void:
	sim = MatchSim.create(Game.roster, Game.match_seed)
	my_id = Game.my_id
	for f in sim.fighters:
		if f.is_bot:
			bots[f.id] = Bot.new(Game.match_seed + f.id * 7919)
	add_child(arena_view)
	arena_view.setup(sim.arena)
	add_child(cam)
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
	_sync_items()
	cam.frame(_points(), 0.0, true)

func _physics_process(_dt: float) -> void:
	var dt := Tuning.TICK
	var inputs := {}
	for id in bots:
		inputs[id] = bots[id].think(sim, sim.fighters[id], dt)
	var mine := input.poll()
	if not bots.has(my_id):
		inputs[my_id] = mine
	for e in sim.step(inputs, dt):
		_on_event(e)
	for v in fighter_views:
		v.tick()
	_sync_items()
	for id in item_views:
		item_views[id].tick()
	if _over_t > 0.0:
		_over_t -= dt
		if _over_t <= 0.0:
			_show_results()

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

func _process(dt: float) -> void:
	var a := Engine.get_physics_interpolation_fraction()
	for v in fighter_views:
		v.render(a, dt, sim.arena)
	for id in item_views:
		var it: Item = item_views[id].it
		item_views[id].render(a, dt, sim.arena, fighter_views[it.holder] if it.holder >= 0 else null)
	arena_view.render(sim.arena, dt)
	cam.frame(_points(), dt)
	var me := sim.fighter(my_id)
	var holding := me != null and (me.held_item >= 0 or me.held_fighter >= 0)
	if holding != input.holding:
		input.holding = holding
		input.queue_redraw()

func _name(id: int) -> String:
	return sim.fighters[id].name

func _color(id: int) -> Color:
	return UiKit.player_color(sim.fighters[id].color)

func _on_event(e: Dictionary) -> void:
	match e.e:
		"go":
			hud.say("THROW!", 0.9)
		"throw", "grab_fighter", "pickup", "miss":
			fighter_views[e.id].swing()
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
		"land":
			fx.burst(e.p, Color("#f2e3c4"), 4, 2.5, 0.12)
		"escape":
			fx.ring(sim.fighters[e.id].pos, 1.6, Color(1, 1, 1, 0.8))
		"fall":
			hud.hit(e.id)
			if e.id == my_id:
				Game.vibrate(120, 0.8)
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
	box.add_child(UiKit.button("Leave match", func(): Game.goto("res://scenes/menu.tscn"), 32, 420))
	b.grab_focus()

func close_overlay() -> void:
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
	var b := UiKit.big_button("REMATCH", func(): Game.start_solo(sim.fighters.size() - 1))
	box.add_child(b)
	box.add_child(UiKit.button("Main menu", func(): Game.goto("res://scenes/menu.tscn"), 30, 420))
	b.grab_focus()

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
