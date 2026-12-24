extends "res://tests/sim_case.gd"
## Movement, falling, LP, respawn, win/draw and sudden death.

func test_walks_at_run_speed() -> void:
	var s := make()
	s.fighters[0].pos = Vector3(-8, 0, 0)
	run(s, 1.0, {0: inp(1, 0)})
	near(s.fighters[0].pos.x, -8.0 + Tuning.RUN_SPEED, 0.6)
	near(s.fighters[0].pos.y, 0.0)

func test_input_cannot_exceed_full_speed() -> void:
	var s := make()
	s.fighters[0].pos = Vector3(-8, 0, 0)
	run(s, 0.5, {0: inp(50, 0)})
	check(Vector2(s.fighters[0].vel.x, s.fighters[0].vel.z).length() <= Tuning.RUN_SPEED + 0.01, "clamped")

func test_nan_input_is_ignored() -> void:
	var s := make()
	run(s, 0.1, {0: inp(NAN, INF)})
	check(s.fighters[0].pos.is_finite(), "finite")

func test_jump_goes_up_and_lands() -> void:
	var s := make()
	s.step({0: inp(0, 0, false, true)}, DT)
	run(s, 0.2)
	check(s.fighters[0].pos.y > 0.8, "in the air")
	run(s, 1.0)
	near(s.fighters[0].pos.y, 0.0)
	check(s.fighters[0].grounded, "landed")

func test_blocks_stop_walkers_but_can_be_jumped_on() -> void:
	var s := make()
	var b: Dictionary = s.arena.blocks[0]
	var f := s.fighters[0]
	f.pos = Vector3(b.c.x - b.h.x - 1.5, 0, b.c.y)
	run(s, 1.0, {0: inp(1, 0)})
	check(f.pos.x < b.c.x - b.h.x, "blocked")
	s.step({0: inp(1, 0, false, true)}, DT)
	run(s, 0.45, {0: inp(1, 0)})
	run(s, 0.3)
	near(f.pos.y, b.top, 0.01, "stands on top")

func test_walking_off_costs_30_then_respawns_protected() -> void:
	var s := make()
	var f := s.fighters[0]
	f.pos = Vector3(11.5, 0, 0)
	var ev := []
	for i in 240:
		ev.append_array(s.step({0: inp(1, 0)} if f.lp == 100.0 else {}, DT))
		if f.respawn_t > 0.0:
			break
	check(has(ev, "fall"), "fall event")
	near(f.lp, 70.0)
	run(s, Tuning.RESPAWN_TIME + 0.05)
	check(f.protect_t > 1.5, "protected")
	check(absf(f.pos.x) < 8.0 and s.arena.has_floor(f.pos.x, f.pos.z), "back over the floor")
	s.damage(f, 50.0, 1)
	near(f.lp, 70.0, 0.001, "protection blocks damage")

func test_fall_at_low_lp_is_game_over_and_wins_match() -> void:
	var s := make()
	s.fighters[0].lp = 20.0
	s.fighters[0].pos = Vector3(14, 0, 0)
	var ev := run(s, 2.0)
	check(s.fighters[0].out, "out")
	check(has(ev, "ko"), "ko event")
	check(s.over, "over")
	eq(s.winner, 1)

func test_simultaneous_out_is_draw() -> void:
	var s := make()
	for f in s.fighters:
		s.damage(f, 200.0, -1)
	s.step({}, DT)
	check(s.over, "over")
	eq(s.winner, -1)

func test_no_damage_after_match_over() -> void:
	var s := make()
	s.damage(s.fighters[0], 200.0, 1)
	s.step({}, DT)
	s.damage(s.fighters[1], 200.0, 0)
	eq(s.winner, 1)
	check(not s.fighters[1].out, "winner stays in")

func test_disconnect_puts_player_out() -> void:
	var s := make(3)
	s.remove_player(0)
	s.step({}, DT)
	check(s.fighters[0].out and not s.over, "two remain")

func test_countdown_freezes_everyone() -> void:
	var s := MatchSim.create([{"name": "a"}, {"name": "b"}], 5)
	var p := s.fighters[0].pos
	run(s, 1.0, {0: inp(1, 0, true, true)})
	eq(s.fighters[0].pos, p)
	run(s, Tuning.COUNTDOWN)
	check(s.countdown <= 0.0, "started")

func test_eight_players_start_apart_on_the_floor() -> void:
	var roster := []
	for i in 8:
		roster.append({"name": str(i)})
	var s := MatchSim.create(roster, 1)
	for a in s.fighters:
		check(s.arena.has_floor(a.pos.x, a.pos.z) and s.arena.floor_y(a.pos.x, a.pos.z, 9.0) == 0.0, "on open floor")
		for b in s.fighters:
			check(a == b or a.pos.distance_to(b.pos) > 2.5, "apart")
	check(s.items.size() >= 10 and s.items.size() <= Tuning.MAX_ITEMS, "objects ready")

func test_sudden_death_crumbles_and_always_ends() -> void:
	var s := make()
	s.time = Tuning.SUDDEN_DEATH_AT - 0.01
	var ev := run(s, Tuning.RING_WARN + 0.1)
	check(has(ev, "warn_ring") and has(ev, "ring"), "ring events")
	check(not s.arena.has_floor(11.5, 0), "outer floor gone")
	check(s.arena.has_floor(0, 0), "middle remains")
	run(s, 90.0)
	check(s.over, "match ended")

func test_same_seed_same_match() -> void:
	var out := []
	for k in 2:
		var s := MatchSim.create([{"name": "a"}, {"name": "b"}], 77)
		run(s, 8.0, {0: inp(0.3, 0.4, true), 1: inp(-1, 0.1)})
		out.append([s.fighters[0].pos, s.fighters[1].pos, s.items.map(func(i): return i.pos)])
	eq(out[0], out[1])
