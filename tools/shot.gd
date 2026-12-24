extends SceneTree
## Screenshots of the real game. godot --path . -s res://tools/shot.gd -- out.png key=value...
## scene=menu|match  secs=6  w,h  bots=7  touch=1  auto=1 (bot plays you)  seed=1  at=hold|over|pause

func _initialize() -> void:
	var kv := {"scene": "match", "secs": "6", "w": "1600", "h": "900", "bots": "7", "seed": "1"}
	var args := OS.get_cmdline_user_args()
	for a in args.slice(1):
		var p := a.split("=")
		kv[p[0]] = p[1]
	await process_frame
	var game: Node = root.get_node("Game")
	game.set_meta("no_save", true)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(kv.w), int(kv.h))
	vp.size_2d_override = Vector2i(int(1600.0 * maxf(1.0, (float(kv.w) / float(kv.h)) / (16.0 / 9.0))), 0)
	vp.size_2d_override.y = int(vp.size_2d_override.x * float(kv.h) / float(kv.w))
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_2X
	root.add_child(vp)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.match_seed = int(kv.seed)
	game.match_stage = int(kv.get("stage", "0"))
	game.look = load("res://src/core/look.gd").clean(Array(kv.get("look", "0,0,0,0").split(",")).map(func(x): return int(x)))
	for x in kv.get("set", "").split(",", false):      # e.g. set=swap:1,buttons:2
		game.settings[x.get_slice(":", 0)] = int(x.get_slice(":", 1))
	if kv.has("time"):
		game.set_meta("start_time", float(kv.time))
	game.roster = [{"name": "Player", "color": 0, "is_bot": kv.has("auto"), "look": game.look, "power": int(kv.get("power", "0"))}]
	for i in int(kv.bots):
		game.roster.append({"name": load("res://src/core/bot.gd").NAMES[i], "color": i + 1, "is_bot": true, "look": [(i + 2) % 13, i % 7, i % 6, i % 8], "power": (i + 1 + int(kv.seed)) % 10})
	var n: Node = load("res://scenes/%s.tscn" % kv.scene).instantiate()
	vp.add_child(n)
	if kv.scene == "match" and kv.has("touch"):
		n.input.mode = "touch"
	var t := 0.0
	var worst := 0.0
	var frames := 0
	var began := Time.get_ticks_msec()
	while t < float(kv.secs):
		var a := Time.get_ticks_usec()
		await process_frame
		t += root.get_process_delta_time()
		frames += 1
		worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
	if kv.get("at", "") == "pause":
		n.open_pause()
	elif kv.get("at", "") == "over":
		Engine.physics_ticks_per_second = 900      # fast-forward to the end
		Engine.max_physics_steps_per_frame = 40
		while not (n.sim.over and n._over_t <= 0.0):
			await process_frame
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[0])
	print("saved %s after %d frames, %.0f fps avg" % [args[0], frames, frames * 1000.0 / maxf(1, Time.get_ticks_msec() - began)])
	quit()
