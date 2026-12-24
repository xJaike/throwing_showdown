extends SceneTree
## One process of a LAN test; see net_test.sh.
## Args: role=host|client  id=N  scenario=full|quit|hostquit|late  base=PORT  clients=N

var kv := {}
var t0 := Time.get_ticks_msec()
var game: Node

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		kv[p[0]] = p[1]
	Engine.physics_ticks_per_second = 120     # matches play at double speed
	await process_frame
	game = root.get_node("Game")
	game.set_meta("no_save", true)
	game.set_meta("autopilot", int(kv.id) * 31 + 5)
	game.player_name = "P" + kv.id
	game.color = 2                          # everyone wants the same colour
	game.power = int(kv.id) % 10
	game.look = [int(kv.id), 1, 2, 3]
	var S: GDScript = load("res://src/net/session.gd")
	var D: GDScript = load("res://src/net/discovery.gd")
	S.PORT = int(kv.base)
	D.PORT = int(kv.base) + 1
	if kv.role == "host":
		await _host(S)
	else:
		await _client(S)

func _host(S: GDScript):
	var n = S.create()
	var err: String = n.host_game()
	if err != "":
		return await _done(false, err)
	n.set_stage({"full": 5, "quit": 1, "late": 3}.get(kv.scenario, 0))
	if kv.scenario == "late":
		n.set_bots(3)
	if not await _until(func(): return n.players.size() == int(kv.clients) + 1 and n.can_start(), 15.0):
		return await _done(false, "players missing: %d" % n.players.size())
	var colors := {}
	for p in n.players.values():
		colors[p.color] = true
	if colors.size() != n.players.size():
		return await _done(false, "colours clash")
	n.start_match()
	if not await _until(_in_match, 10.0):
		return await _done(false, "no match")
	var m = current_scene
	if kv.scenario == "hostquit":
		await create_timer(4.0).timeout
		n.leave()
		return await _done(true, "left on purpose")
	if not await _until(func(): return m.sim.over, 100.0):
		return await _done(false, "match did not end")
	_result(m)
	if kv.scenario == "quit" and not m.sim.fighters.any(func(f): return f.name == "P2" and f.out):
		return await _done(false, "the player who quit is still in")
	await create_timer(1.5).timeout
	n.back_to_lobby()
	var want := int(kv.clients) + (1 if kv.scenario == "late" else 0) + (0 if kv.scenario == "quit" else 1)
	if not await _until(func(): return current_scene and current_scene.name == "Lobby" and n.players.size() == want, 5.0):
		return await _done(false, "lobby has %d, wanted %d" % [n.players.size(), want])
	await create_timer(2.0).timeout
	await _done(true, "")

func _client(S: GDScript):
	var late: bool = kv.id == "9"
	if late:
		await create_timer(5.0).timeout
	if kv.scenario == "late" and not late:
		return await _client_ui()
	var n = S.create()
	n.discovery.start_client()
	if not await _until(func(): return not n.discovery.hosts.is_empty(), 12.0):
		return await _done(false, "discovery found nothing")
	if kv.scenario == "hostquit":               # heard at a dead address first: must move on to the real one
		n.join_game("192.0.2.1", n.discovery.hosts.keys())
	else:
		n.join_game(n.discovery.hosts.keys()[0])
	if not await _until(func(): return n.players.size() > 0, 6.0):
		return await _done(false, "could not join")
	if late:
		if not n.in_match or n.match_node:
			return await _done(false, "should be waiting in the lobby")
		var back := await _until(func(): return not n.in_match, 100.0)
		return await _done(back, "waited for the match to finish")
	return await _play(n)

## Joins and readies up through the real screens with a controller.
func _client_ui():
	change_scene_to_file("res://scenes/join.tscn")
	if not await _until(func(): return current_scene and current_scene.name == "Join" and current_scene.list.get_child_count() > 0, 12.0):
		return await _done(false, "join screen lists nothing")
	await create_timer(0.6).timeout
	if current_scene.list.get_child_count() != 1:
		return await _done(false, "same game listed twice")
	await _press_a()
	if not await _until(func(): return current_scene and current_scene.name == "Lobby", 6.0):
		return await _done(false, "join button did nothing")
	await create_timer(0.3).timeout
	await _press_a()
	return await _play(game.net)

func _press_a() -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_A
		e.pressed = down
		Input.parse_input_event(e)
		for i in 4:
			await process_frame

func _play(n):
	if kv.scenario != "late":
		n.set_profile(game.profile(true))
	if not await _until(_in_match, 20.0):
		return await _done(false, "no match")
	var m = current_scene
	if m.sim.fighters.filter(func(f): return f.look == game.look).size() != 1 or m.sim.arena.stage != {"full": 5, "quit": 1, "late": 3}.get(kv.scenario, 0):
		return await _done(false, "wrong stage or look")
	if kv.scenario == "quit" and kv.id == "2":
		await create_timer(4.0).timeout
		n.leave()
		return await _done(true, "left on purpose")
	if kv.scenario == "hostquit":
		var told := await _until(func(): return n == null or not is_instance_valid(n) or n.ended, 20.0)
		await create_timer(0.5).timeout
		return await _done(told and current_scene.name == "Menu", "back at the menu")
	# measure how far your own fighter jumps on screen, frame to frame
	var last: Vector3 = m.fighter_views[m.my_id].position
	var jumps := 0
	var frames := 0
	var calm := 0           # frames since a legitimate jump: respawn, blink, grab or release
	var was := []
	while not m.sim.over:
		await physics_frame
		if not is_instance_valid(m) or _secs() > 120.0:
			return await _done(false, "match vanished")
		var now: Vector3 = m.fighter_views[m.my_id].position
		var f = m.sim.fighters[m.my_id]
		frames += 1
		var state := [f.active(), f.held_by, f.thrown, f.cool_t > 5.8]
		calm = calm + 1 if state == was else 0
		was = state
		if calm > 12 and f.active() and f.held_by < 0 and now.distance_to(last) > 0.6:
			jumps += 1
		last = now
	await create_timer(0.8).timeout
	_result(m)
	print("SMOOTH id=%s jumps=%d of %d" % [kv.id, jumps, frames])
	if not await _until(func(): return current_scene and current_scene.name == "Lobby", 8.0):
		return await _done(false, "not returned to the lobby")
	await _done(true, "")

func _in_match() -> bool:
	return current_scene != null and current_scene.name == "Match"

func _result(m) -> void:
	print("RESULT winner=%d kos=%s lp=%s" % [m.sim.winner, m.sim.fighters.map(func(f): return f.kos), m.sim.fighters.map(func(f): return snappedf(f.lp, 0.1))])

func _until(f: Callable, secs: float) -> bool:
	var end := _secs() + secs
	while _secs() < end:
		if f.call():
			return true
		await process_frame
	return false

func _secs() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0

func _done(ok: bool, why: String):
	print("%s %s id=%s %s" % ["PASS" if ok else "FAIL", kv.role, kv.id, why])
	await create_timer(0.3).timeout
	quit(0 if ok else 1)
