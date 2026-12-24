extends Node3D
## Title screen with a few brawlers posing on the arena.

var bots_label: Label

func _ready() -> void:
	var stage := ArenaView.new()
	add_child(stage)
	stage.setup(Arena.new())
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.position = Vector3(-1.0, 4.6, 11.5)
	cam.look_at(Vector3(-1.6, 1.3, 0))
	for i in 5:
		var f := Fighter.new()
		f.color = i
		f.pos = Vector3(-0.2 + (i % 3) * 1.6, 0, 3.4 - (i / 3) * 1.8)
		f.facing = PI * 0.5 + 0.15
		var v := FighterView.new()
		add_child(v)
		v.setup(f, false)
		if i == 1:
			f.held_item = 1
			var it := Item.new()
			it.kind = Item.ROCKET
			it.state = Item.HELD
			var iv := ItemView.new()
			add_child(iv)
			iv.setup(it)
			_statues.append([iv, v])
		_views.append(v)
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.theme = UiKit.theme()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(UiKit.BG, 0.9)
	ui.add_child(back)
	back.anchor_bottom = 1.0
	back.offset_right = 716
	var m := MarginContainer.new()
	ui.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	for s in ["left", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 70)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(box)
	box.add_child(UiKit.title("THROWING", 92, UiKit.ACCENT2))
	box.add_child(UiKit.title("SHOWDOWN", 92, UiKit.TEXT))
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(UiKit.button("-", func(): _set_bots(-1), 36, 76))
	bots_label = UiKit.label("", 30)
	bots_label.custom_minimum_size.x = 190
	bots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(bots_label)
	row.add_child(UiKit.button("+", func(): _set_bots(1), 36, 76))
	var play := UiKit.big_button("PLAY", func(): Game.start_solo(Game.bots))
	box.add_child(play)
	if not OS.has_feature("mobile"):
		box.add_child(UiKit.button("Quit", func(): get_tree().quit(), 30, 360))
	_set_bots(0)
	play.grab_focus()

var _views: Array = []
var _statues: Array = []

func _set_bots(d: int) -> void:
	Game.bots = clampi(Game.bots + d, 1, Tuning.MAX_PLAYERS - 1)
	bots_label.text = "%d bot%s" % [Game.bots, "" if Game.bots == 1 else "s"]

func _process(dt: float) -> void:
	for v in _views:
		v.render(1.0, dt, _arena)
	for s in _statues:
		s[0].render(1.0, dt, _arena, s[1])

var _arena := Arena.new()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
