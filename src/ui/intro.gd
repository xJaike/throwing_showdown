extends Control
## The developer's emblem when the game starts. Any press skips it.

const EMBLEM := "res://assets/brand/jake_side_quests.webp"

var _left := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = ProjectSettings.get_setting("application/boot_splash/bg_color")     # no flash after the boot screen
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var e := emblem(0.0)
	add_child(e)
	e.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 70)
	e.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(e, "modulate:a", 1.0, 0.45)
	t.tween_interval(1.5)
	t.tween_property(e, "modulate:a", 0.0, 0.35)
	t.tween_callback(_leave)

static func emblem(side: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(EMBLEM)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(side, side)
	return r

func _input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()      # or the title's first button would react too
		_leave()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()

func _leave() -> void:
	if not _left:
		_left = true
		Game.goto("res://scenes/menu.tscn")
