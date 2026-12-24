extends "res://tests/sim_case.gd"
## Stage maps, hazards and timed actions.

func spot(s: MatchSim, ch: String) -> Vector3:
	for r in s.arena.rows:
		for c in s.arena.cols:
			if s.arena.map[r][c] == ch:
				var p := s.arena.tile_center(c, r)
				return Vector3(p.x, 0, p.y)
	return Vector3.INF

func test_maps_are_well_formed_and_reachable() -> void:
	for i in Stages.LIST.size():
		var a := Arena.new(i)
		var n: String = Stages.LIST[i].name
		var from := a.tile_of(a.start_pos(0, 8).x, a.start_pos(0, 8).z)
		a.path_dir(Vector3(-a.full.x + 1, 0, 0), Vector3(a.full.x - 1, 0, 0))
		a._nav = null
		a._nav_rings = -1
		for r in a.rows:
			eq(a.map[r].length(), a.cols, "%s row %d" % [n, r])
			for ch in a.map[r]:
				check(ch in "#.BHLIST<>^v", "%s has '%s'" % [n, ch])
		# flood fill: every open tile can be walked to without crossing holes or lava
		var seen := {from: true}
		var todo := [from]
		while not todo.is_empty():
			var t: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = t + d
				if q.x >= 0 and q.y >= 0 and q.x < a.cols and q.y < a.rows and not seen.has(q) and not a.map[q.y][q.x] in [".", "L"]:
					seen[q] = true
					todo.append(q)
		for r in a.rows:
			for c in a.cols:
				check(not a._open(Vector2i(c, r)) or seen.has(Vector2i(c, r)), "%s tile %d,%d cut off" % [n, c, r])

func test_new_stages_are_over_twice_as_large() -> void:
	var small := Arena.new(Stages.YARD).full
	var big := Arena.new(0).full
	check(big.x * big.y > small.x * small.y * 2.0, "larger")

func test_everyone_starts_safely_on_every_stage() -> void:
	for st in Stages.LIST.size():
		for n in [2, 8]:
			var roster := []
			for i in n:
				roster.append({"name": str(i)})
			var s := MatchSim.create(roster, 4, st)
			for f in s.fighters:
				check(not s.arena.unsafe(f.pos.x, f.pos.z), "%s start" % Stages.LIST[st].name)
				for o in s.fighters:
					check(o == f or o.pos.distance_to(f.pos) > 1.9, "%s apart" % Stages.LIST[st].name)
			for it in s.items:
				check(not s.arena.unsafe(it.pos.x, it.pos.z), "%s object" % Stages.LIST[st].name)

func test_lava_burns_and_eats_objects() -> void:
	var s := MatchSim.bare(2, 1)
	var p := spot(s, "L")
	s.fighters[0].pos = p
	s.damage(s.fighters[0], 1.0, 1)
	s.fighters[0].mercy_t = 0.0
	s.fighters[0].grounded = true
	s.fighters[0].stun_t = 0.0
	s.step({}, DT)
	near(s.fighters[0].lp, 89.0)
	near(s.fighters[0].stun_t, 0.0, 0.001, "you can run out")
	var it := s.spawn_item(Item.STONE, p + Vector3(0, 2, 0))
	run(s, 1.5)
	check(s.item(it.id) == null, "burned")
	s.fighters[0].lp = 5.0
	s.fighters[0].pos = p
	run(s, 2.0)
	eq(s.fighters[1].kos, 1, "credit for whoever put you there")

func test_ice_is_slippery() -> void:
	var gone := []
	for ch in ["#", "I"]:
		var s := MatchSim.bare(2, 2)
		var f := s.fighters[0]
		f.pos = Vector3(0, 0, 11) if ch == "#" else Vector3(0, 0, 5)
		f.vel = Vector3(4, 0, 0)
		run(s, 0.6)
		gone.append(f.pos.x)
	check(gone[1] > gone[0] * 2.5, str(gone))

func test_belts_carry_players_and_objects() -> void:
	var s := MatchSim.bare(2, 4)
	s.fighters[0].pos = Vector3(-10, 0, -9)
	var it := s.spawn_item(Item.BOX, Vector3(-6, 0.45, -9))
	run(s, 1.0)
	near(s.fighters[0].pos.x, -10 + Tuning.BELT_SPEED, 0.1)
	near(it.pos.x, -6 + Tuning.BELT_SPEED, 0.15)

func test_spikes_warn_then_strike() -> void:
	var s := MatchSim.bare(2, 4)
	var last := 0
	for i in 600:
		var st := Arena.spike_state("S", i / 60.0)
		check(not (st == 2 and last == 0), "always a warning first")
		last = st
	s.fighters[0].pos = spot(s, "S")
	run(s, Tuning.SPIKE_PERIOD - Tuning.SPIKE_UP - 0.1)
	near(s.fighters[0].lp, 100.0)
	run(s, 0.3)
	near(s.fighters[0].lp, 86.0)

func test_lightning_is_announced_and_matches_the_marks() -> void:
	var s := MatchSim.bare(2, 5)
	s.fighters[0].protect_t = 0.0
	s.time = Tuning.STORM_FIRST - 1.0
	var marks := s.arena.strikes(s.time)
	eq(marks.size(), Tuning.STORM_BOLTS)
	s.fighters[0].pos = marks[0].p
	s.fighters[1].pos = Vector3(0, 0, 0) if marks.all(func(m): return m.p.length() > 4.0) else s.fighters[1].pos
	var ev := run(s, 1.2)
	eq(ev.filter(func(e): return e.e == "bolt").size(), Tuning.STORM_BOLTS)
	check(s.fighters[0].lp <= 81.0, "struck")

func test_grabbing_takes_time_and_slows_you() -> void:
	var s := make()
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[1].pos = Vector3(-4.8, 0, 0)
	s.step({0: inp(0, 0, true)}, DT)
	eq(s.fighters[0].held_fighter, -1, "not instant")
	run(s, 0.2, {1: inp(1, 0)})
	s.fighters[1].pos.x = 0.0
	run(s, 0.3)
	eq(s.fighters[0].held_fighter, -1, "stepping away dodges it")
	eq(s.fighters[0].act, Fighter.MISS)

func test_heavier_things_take_longer() -> void:
	var times := []
	for k in [Item.STONE, Item.BARREL]:
		var s := make()
		s.fighters[0].pos = Vector3(-6, 0, 0)
		s.fighters[0].facing = 0.0
		s.spawn_item(k, Vector3(-5.4, 0, 0))
		s.step({0: inp(0, 0, true)}, DT)
		var t := 0
		while s.fighters[0].act != Fighter.IDLE:
			s.step({}, DT)
			t += 1
		times.append(t / 60.0)
	check(times[0] > 0.4 and times[1] > times[0] + 0.3, str(times))

func test_a_hit_interrupts_a_throw() -> void:
	var s := make()
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0
	var it := s.spawn_item(Item.BARREL, Vector3(-5.4, 0, 0))
	act(s, 0)
	s.step({0: inp(0, 0, true)}, DT)
	eq(s.fighters[0].act, Fighter.WINDUP)
	s.damage(s.fighters[0], 5.0, 1)
	run(s, 0.6)
	eq(it.state, Item.REST)
	near(s.fighters[1].lp, 100.0)

func test_looks_are_cleaned() -> void:
	eq(Look.clean([99, -3, "x", 2]), [Look.HATS.size() - 1, 0, 0, 2])
	eq(Look.clean("junk"), [0, 0, 0, 0])
