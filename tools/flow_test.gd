extends SceneTree
## Drives the real scenes with real input events: menu, match, pause, leave.

var bad := 0

func _initialize() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.set_meta("no_save", true)
	game.bots = 2
	change_scene_to_file("res://scenes/intro.tscn")
	await _until(func(): return current_scene and current_scene.name == "Intro")
	await _pad(JOY_BUTTON_A)
	await _until(func(): return current_scene and current_scene.name == "Menu")
	await _frames(20)
	_check(current_scene.name == "Menu", "a press skips the intro and nothing more")
	await _key(KEY_ENTER)                       # PLAY SOLO has focus
	await _until(func(): return current_scene and current_scene.name == "Lobby")
	await _frames(3)
	current_scene.powers.get_child(5).pressed.emit()
	_check(game.power == 5, "power picked")
	await _pad(JOY_BUTTON_A)                    # START has focus
	await _until(func(): return current_scene and current_scene.get("sim") != null)
	var m = current_scene
	_check(m.sim.fighters.size() == 3, "you and 2 bots")
	_check(m.sim.fighters[0].power == 5, "your power is in the match")
	Engine.physics_ticks_per_second = 240
	await _until(func(): return m.sim.countdown <= 0.0)
	Engine.physics_ticks_per_second = 60
	var me = m.sim.fighters[0]
	var x: float = me.pos.x
	_send_key(KEY_A, true)
	await _frames(20)
	_send_key(KEY_A, false)
	_check(me.pos.x < x - 0.3 or me.stun_t > 0.0 or me.held_by >= 0, "keyboard moves you")
	await _pad(JOY_BUTTON_START)
	_check(m._overlay != null, "Start opens the menu")
	await _pad(JOY_BUTTON_B)
	_check(m._overlay == null and m.input.enabled, "B closes it")
	var t: float = m.sim.time
	await _key(KEY_ESCAPE)
	_check(m._overlay != null, "Esc opens the menu")
	await _frames(20)
	_check(m.sim.time > t, "match keeps running behind the menu")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	var before: int = game.settings.music
	await _pad(JOY_BUTTON_A)                    # first "<" has focus: music down
	_check(game.settings.music == before - 1, "settings change during a match")
	await _pad(JOY_BUTTON_B)
	_check(m._overlay == null, "B closes settings")
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	await _until(func(): return current_scene and current_scene.name == "Menu")
	_check(current_scene.name == "Menu", "controller can leave")
	await _firewall(game)
	print("flow: %d failed" % bad)
	quit(bad)

func _firewall(game: Node) -> void:
	var F: GDScript = load("res://src/net/firewall.gd")
	var D: GDScript = load("res://src/ui/firewall_dialog.gd")
	load("res://src/net/session.gd").PORT = 47851
	load("res://src/net/discovery.gd").PORT = 47850
	var conf := "user://flow_ufw.conf"
	FileAccess.open(conf, FileAccess.WRITE).store_string("ENABLED=yes\n")
	F.UFW_CONF = conf
	F.UFW_DEFAULTS = conf
	F.UFW_RULES = "user://none"
	game.set_meta("firewall_test", true)
	game.firewall_ok = []                       # not what this PC's player already allowed
	game.firewall_asked = false
	D.runner = "/usr/bin/false"                 # as if the password window was cancelled
	load("res://src/net/session.gd").create().host_game()
	change_scene_to_file("res://scenes/lobby.tscn")
	await _until(func(): return current_scene and current_scene.name == "Lobby")
	await _frames(3)
	var l = current_scene
	if F.networks().is_empty():
		print("  skip firewall dialog: this PC has no network")
	else:
		_check(l._dialog != null, "host is asked about the firewall")
		await _pad(JOY_BUTTON_A)
		await _until(func(): return not l._dialog.busy())
		_check(l._dialog != null and l._dialog.allow.text == "TRY AGAIN", "cancelling is explained")
		await _pad(JOY_BUTTON_B)
		_check(l._dialog == null and l._firewall.visible, "Not now keeps a button")
		_check(game.firewall_ok.is_empty(), "nothing counted as allowed")
		l._firewall.pressed.emit()
		D.runner = "/usr/bin/true"
		await _frames(2)
		await _pad(JOY_BUTTON_A)
		await _until(func(): return l._dialog == null)
		_check(not l._firewall.visible and not game.firewall_ok.is_empty(), "allowed: button goes away")
	game.net.leave()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(conf))

func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	bad += 0 if ok else 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func _until(f: Callable) -> void:
	for i in 600:
		if f.call():
			return
		await physics_frame
	_check(false, "timed out waiting")

func _send_key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func _key(k: Key) -> void:
	_send_key(k, true)
	await _frames(3)
	_send_key(k, false)
	await _frames(3)

func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(3)
