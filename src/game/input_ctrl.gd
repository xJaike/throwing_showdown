class_name InputCtrl
extends Control
## Touch, controller and keyboard input for the local player, plus the on-screen controls.
## poll() returns the simulation input; button presses are remembered until polled.

signal pause_pressed
signal mode_changed(mode: String)

const DEADZONE := 0.2
const KEYS := {KEY_J: "grab", KEY_SPACE: "jump", KEY_K: "power"}
const PAD := {JOY_BUTTON_X: "grab", JOY_BUTTON_A: "jump", JOY_BUTTON_B: "power"}
const MOVE_KEYS := {KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT,
	KEY_W: Vector2.UP, KEY_UP: Vector2.UP, KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN}

var mode := "keys"              # "touch", "pad" or "keys": whatever was used last
var enabled := true
var buttons := {}               # action -> {c: Vector2, r: float}
var holding := false            # changes the main button's label
var power := -1
var cool := 0.0
var armed := false
var mirrored := false           # stick on the right, buttons on the left
var button_scale := 1.0
var _edges := {}
var _held_keys := {}
var _pad_stick := Vector2.ZERO
var _dpad := {}
var _trigger_down := false
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _button_touch := {}         # touch index -> action

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"):
		mode = "touch"
	add_to_group("touch")
	resized.connect(layout)
	Input.joy_connection_changed.connect(func(_d, on):
		if not on:
			_pad_stick = Vector2.ZERO
			_dpad.clear())
	layout()

func unit() -> float:
	return minf(size.x / 1600.0, size.y / 900.0)

func use_settings(s: Dictionary) -> void:
	mirrored = s.swap == 1
	button_scale = Prefs.BUTTON_SCALE[s.buttons]
	layout()

func layout() -> void:
	var u := unit()
	var b := u * button_scale
	var side := -1.0 if mirrored else 1.0
	var corner := Vector2(190.0 * b if mirrored else size.x - 190.0 * b, size.y - 190.0 * b)
	buttons = {
		"grab": {"c": corner, "r": 112.0 * b},
		"jump": {"c": corner + Vector2(-225 * side, 65) * b, "r": 78.0 * b},
		"power": {"c": corner + Vector2(-40 * side, -225) * b, "r": 78.0 * b},
		"pause": {"c": Vector2(size.x - 62.0 * u, 62.0 * u), "r": 38.0 * u},
	}
	queue_redraw()

func set_enabled(on: bool) -> void:
	enabled = on
	clear()

func clear() -> void:
	_edges.clear()
	_held_keys.clear()
	_dpad.clear()
	_pad_stick = Vector2.ZERO
	_stick = Vector2.ZERO
	_stick_touch = -1
	_button_touch.clear()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		clear()

func _set_mode(m: String) -> void:
	if m != mode:
		mode = m
		mode_changed.emit(m)
		queue_redraw()

func _input(e: InputEvent) -> void:
	if enabled:
		handle(e)

func handle(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_set_mode("touch")
		if e.pressed and not e.canceled:
			_touch_down(e.index, e.position)
		else:
			_touch_up(e.index)
	elif e is InputEventScreenDrag:
		if e.index == _stick_touch:
			_move_stick(e.position)
	elif e is InputEventJoypadButton:
		_set_mode("pad")
		if e.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			_dpad[e.button_index] = e.pressed
		elif e.pressed and PAD.has(e.button_index):
			_edges[PAD[e.button_index]] = true
		elif e.pressed and e.button_index == JOY_BUTTON_START:
			pause_pressed.emit()
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > 0.4:
			_set_mode("pad")
		match e.axis:
			JOY_AXIS_LEFT_X:
				_pad_stick.x = e.axis_value
			JOY_AXIS_LEFT_Y:
				_pad_stick.y = e.axis_value
			JOY_AXIS_TRIGGER_RIGHT:
				var down: bool = e.axis_value > 0.5
				if down and not _trigger_down:
					_edges["power"] = true
				_trigger_down = down
	elif e is InputEventKey and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
		if MOVE_KEYS.has(k) or KEYS.has(k):
			_set_mode("keys")
		if MOVE_KEYS.has(k):
			_held_keys[k] = e.pressed
		elif e.pressed and KEYS.has(k):
			_edges[KEYS[k]] = true
		elif e.pressed and k == KEY_ESCAPE:
			pause_pressed.emit()

func _touch_down(index: int, p: Vector2) -> void:
	var best := ""
	var bd := INF
	for b in buttons:
		var d: float = p.distance_to(buttons[b].c)
		if d < buttons[b].r * 1.3 and d < bd:
			bd = d
			best = b
	if best == "pause":
		pause_pressed.emit()
	elif best != "":
		_button_touch[index] = best
		_edges[best] = true
	elif (p.x < size.x * 0.5) != mirrored and _stick_touch < 0:
		_stick_touch = index
		_stick_origin = p
		_stick = Vector2.ZERO
	queue_redraw()

func _touch_up(index: int) -> void:
	_button_touch.erase(index)
	if index == _stick_touch:
		_stick_touch = -1
		_stick = Vector2.ZERO
	queue_redraw()

func _move_stick(p: Vector2) -> void:
	var reach := 100.0 * unit()
	var d := p - _stick_origin
	if d.length() > reach:      # the base follows a thumb that slides too far
		_stick_origin = p - d.normalized() * reach
		d = p - _stick_origin
	_stick = d / reach
	queue_redraw()

func stick() -> Vector2:
	if _stick_touch >= 0:
		return _stick if _stick.length() > 0.15 else Vector2.ZERO
	var v := Vector2.ZERO
	for k in _held_keys:
		if _held_keys[k]:
			v += MOVE_KEYS[k]
	v = v.clamp(-Vector2.ONE, Vector2.ONE)
	if v == Vector2.ZERO:
		v = Vector2(int(_dpad.get(JOY_BUTTON_DPAD_RIGHT, false)) - int(_dpad.get(JOY_BUTTON_DPAD_LEFT, false)),
			int(_dpad.get(JOY_BUTTON_DPAD_DOWN, false)) - int(_dpad.get(JOY_BUTTON_DPAD_UP, false)))
	if v == Vector2.ZERO and _pad_stick.length() > DEADZONE:
		v = _pad_stick.normalized() * clampf((_pad_stick.length() - DEADZONE) / (0.95 - DEADZONE), 0.0, 1.0)
	return v.limit_length(1.0)

func poll() -> Dictionary:
	var s := stick()
	var out := {"x": s.x, "z": s.y, "grab": _edges.has("grab"), "jump": _edges.has("jump"), "power": _edges.has("power")}
	_edges.clear()
	return out

func show_power(p: int, cool_t: float, is_armed: bool) -> void:
	if p != power or absf(cool_t - cool) > 0.04 or is_armed != armed or (cool_t <= 0.0) != (cool <= 0.0):
		power = p
		cool = cool_t
		armed = is_armed
		queue_redraw()

func _draw_power(u: float, font: Font) -> void:
	if power < 0:
		return
	var d: Dictionary = buttons["power"]
	var c := Powers.color(power)
	var passive := power == Powers.GRIP
	var ready := cool <= 0.0
	draw_circle(d.c, d.r, Color(0.05, 0.09, 0.18, 0.55))
	if ready:
		draw_circle(d.c, d.r, Color(c, 0.75 if armed else (0.15 if passive else 0.4)))
	draw_arc(d.c, d.r, 0, TAU, 48, Color(c, 0.35), 6.0 * u, true)
	var full: float = maxf(Powers.INFO[power].cd, 0.01)
	draw_arc(d.c, d.r, -PI / 2, -PI / 2 + TAU * (1.0 - clampf(cool / full, 0.0, 1.0)), 48, c, 7.0 * u, true)
	var text: String = Powers.INFO[power].short if ready else str(int(ceil(cool)))
	var fs := int((22.0 if ready else 34.0) * u)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, d.c + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

func _draw() -> void:
	var u := unit()
	if enabled:
		_draw_power(u, UiKit.display_font())
	if mode != "touch" or not enabled:
		return
	if _stick_touch >= 0:
		draw_circle(_stick_origin, 100.0 * u, Color(0.05, 0.09, 0.18, 0.4))
		draw_arc(_stick_origin, 100.0 * u, 0, TAU, 48, Color(1, 1, 1, 0.5), 4.0 * u, true)
		draw_circle(_stick_origin + _stick * 100.0 * u, 46.0 * u, Color(1, 1, 1, 0.55))
	else:
		var c := Vector2(size.x - 230.0 * u if mirrored else 230.0 * u, size.y - 220.0 * u)
		draw_circle(c, 100.0 * u, Color(0.05, 0.09, 0.18, 0.28))
		draw_arc(c, 100.0 * u, 0, TAU, 48, Color(1, 1, 1, 0.45), 4.0 * u, true)
		draw_circle(c, 40.0 * u, Color(1, 1, 1, 0.35))
	var font := UiKit.display_font()
	for b in ["grab", "jump"]:
		var d: Dictionary = buttons[b]
		var down: bool = b in _button_touch.values()
		var col: Color = UiKit.ACCENT if b == "grab" else Color.WHITE
		draw_circle(d.c, d.r, Color(0.05, 0.09, 0.18, 0.5))
		draw_circle(d.c, d.r, Color(col, 0.6 if down else (0.45 if b == "grab" else 0.05)))
		draw_arc(d.c, d.r, 0, TAU, 48, Color(col, 0.9), 5.0 * u, true)
		var text := ("THROW" if holding else "GRAB") if b == "grab" else "JUMP"
		var fs := int((34.0 if b == "grab" else 24.0) * u)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, d.c + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var p: Dictionary = buttons["pause"]
	draw_circle(p.c, p.r, Color(0, 0, 0, 0.35))
	for sx in [-1, 1]:
		draw_rect(Rect2(p.c + Vector2(sx * 9.0 - 4.0, -14.0) * u, Vector2(8, 28) * u), Color.WHITE)
