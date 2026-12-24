extends "res://tests/test_case.gd"
## Touch, controller and keyboard all produce the same simulation input.

func make() -> InputCtrl:
	var c := InputCtrl.new()
	c.size = Vector2(1600, 900)
	c.layout()
	return c

func touch(c: InputCtrl, i: int, p: Vector2, down := true) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	c.handle(e)

func drag(c: InputCtrl, i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	c.handle(e)

func test_touch_move_and_grab_together() -> void:
	var c := make()
	touch(c, 0, Vector2(300, 600))
	drag(c, 0, Vector2(400, 600))
	touch(c, 1, c.buttons.grab.c)
	var o := c.poll()
	near(o.x, 1.0)
	check(o.grab and not o.jump, "grab only")
	check(not c.poll().grab, "one press, one action")
	touch(c, 0, Vector2(400, 600), false)
	near(c.poll().x, 0.0)
	eq(c.mode, "touch")
	c.free()

func test_lifting_button_finger_keeps_moving() -> void:
	var c := make()
	touch(c, 0, Vector2(300, 600))
	drag(c, 0, Vector2(300, 500))
	touch(c, 1, c.buttons.jump.c)
	touch(c, 1, c.buttons.jump.c, false)
	near(c.poll().z, -1.0)
	c.free()

func test_controller_stick_deadzone_and_buttons() -> void:
	var c := make()
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_LEFT_X
	m.axis_value = 0.1
	c.handle(m)
	near(c.poll().x, 0.0, 0.001, "deadzone")
	m.axis_value = 1.0
	c.handle(m)
	near(c.poll().x, 1.0)
	for row in [[JOY_BUTTON_X, "grab"], [JOY_BUTTON_A, "jump"], [JOY_BUTTON_B, "power"]]:
		var b := InputEventJoypadButton.new()
		b.button_index = row[0]
		b.pressed = true
		c.handle(b)
		check(c.poll()[row[1]], row[1])
	eq(c.mode, "pad")
	c.free()

func test_trigger_fires_power_once() -> void:
	var c := make()
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_TRIGGER_RIGHT
	for v in [0.6, 0.8, 1.0]:
		m.axis_value = v
		c.handle(m)
	check(c.poll().power, "fires")
	m.axis_value = 0.9
	c.handle(m)
	check(not c.poll().power, "not again while held")
	c.free()

func test_keyboard_diagonal_is_not_faster() -> void:
	var c := make()
	for k in [KEY_W, KEY_D]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = true
		c.handle(e)
	var o := c.poll()
	near(Vector2(o.x, o.z).length(), 1.0)
	c.free()

func test_controls_fit_every_screen_shape() -> void:
	for s in [Vector2(1600, 900), Vector2(2000, 900), Vector2(1600, 1200)]:
		var c := make()
		c.size = s
		c.layout()
		for b in c.buttons:
			var d: Dictionary = c.buttons[b]
			check(Rect2(Vector2.ZERO, s).encloses(Rect2(d.c - Vector2.ONE * d.r, Vector2.ONE * d.r * 2)), "%s on %s" % [b, s])
			for o in c.buttons:
				check(o == b or d.c.distance_to(c.buttons[o].c) > d.r + c.buttons[o].r, "%s overlaps %s" % [b, o])
		c.free()
