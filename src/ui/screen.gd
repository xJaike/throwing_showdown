class_name Screen
extends Node3D
## Base for menu screens: the arena behind a themed UI. Back = Esc, controller B, Android back.

var ui := Control.new()
var _views: Array[FighterView] = []
var _arena := Arena.new(0)

func _ready() -> void:
	var stage := ArenaView.new()
	add_child(stage)
	_arena.blocks.clear()
	stage.setup(_arena)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.position = Vector3(-1.0, 4.6, 11.5)
	cam.look_at(Vector3(-1.6, 1.3, 0))
	var layer := CanvasLayer.new()
	add_child(layer)
	ui.theme = UiKit.theme()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build()
	Game.apply_settings()
	Sfx.music("menu")

## Override these two.
func build() -> void:
	pass

func on_back() -> void:
	Game.goto("res://scenes/menu.tscn")

func pose(p: Vector3, color: int, facing := PI * 0.5, look := []) -> FighterView:
	var f := Fighter.new()
	f.color = color
	f.look = Look.clean(look)
	f.pos = p
	f.facing = facing
	var v := FighterView.new()
	add_child(v)
	v.setup(f, false)
	_views.append(v)
	return v

func shade(alpha := 0.9) -> void:
	var back := ColorRect.new()
	back.color = Color(UiKit.BG, alpha)
	ui.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Full-screen margin container holding one vertical box.
func page(margin := 44) -> VBoxContainer:
	var m := MarginContainer.new()
	ui.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + s, margin)
	var box := VBoxContainer.new()
	m.add_child(box)
	return box

func hbox(parent: Node, sep := 14) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	parent.add_child(b)
	return b

func _process(dt: float) -> void:
	for v in _views:
		v.render(1.0, dt, _arena)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		on_back()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		on_back()
