extends "res://tests/sim_case.gd"
## All ten powers.

func duel(power: int, gap := 5.0, n := 2) -> MatchSim:
	var s := make(n)
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[0].power = power
	s.fighters[1].pos = Vector3(-6 + gap, 0, 0)
	return s

func give(s: MatchSim, id: int, kind := Item.STONE) -> Item:
	var it := s.spawn_item(kind, s.fighters[id].pos + s.fighters[id].forward() * 0.5)
	s.step({id: inp(0, 0, true)}, DT)
	return it

func use(s: MatchSim, id := 0) -> Array:
	return s.step({id: inp(0, 0, false, false, true)}, DT)

func toss(s: MatchSim, id := 0, secs := 1.5) -> Array:
	var ev := s.step({id: inp(0, 0, true)}, DT)
	ev.append_array(run(s, secs))
	return ev

func test_throw_powers_arm_then_cool_down_on_throw() -> void:
	for p in Powers.THROWS:
		var s := duel(p)
		give(s, 0)
		use(s)
		check(s.fighters[0].armed, "armed %d" % p)
		near(s.fighters[0].cool_t, 0.0)
		s.step({0: inp(0, 0, true)}, DT)
		check(not s.fighters[0].armed, "spent %d" % p)
		near(s.fighters[0].cool_t, Powers.INFO[p].cd, 0.05)
		use(s)
		check(not s.fighters[0].armed, "still cooling %d" % p)

func test_homing_curves_to_an_enemy_a_plain_throw_misses() -> void:
	for armed in [false, true]:
		var s := duel(Powers.HOMING, 8.0)
		s.fighters[1].pos.z = 3.4
		s.fighters[1].pos.x = 1.0
		give(s, 0, Item.ROCKET)
		if armed:
			use(s)
		toss(s)
		eq(s.fighters[1].lp <= 75.0, armed, "armed %s" % armed)

func test_power_throw_damage_and_recoil() -> void:
	var s := duel(Powers.POWER, 5.0, 3)
	s.fighters[2].pos = Vector3(-7, 0, 1.5)
	give(s, 0)
	use(s)
	s.step({0: inp(0, 0, true)}, DT)
	check(s.fighters[0].vel.x < -4.0, "thrower shoved back")
	check(s.fighters[2].vel.z > 2.0, "neighbour shoved")
	run(s, 1.0)
	near(s.fighters[1].lp, 82.0)
	near(s.fighters[2].lp, 100.0, 0.001, "recoil does not hurt")

func test_split_makes_three_at_45_percent() -> void:
	var s := duel(Powers.SPLIT)
	give(s, 0, Item.BOX)
	use(s)
	s.step({0: inp(0, 0, true)}, DT)
	eq(s.items.size(), 3)
	run(s, 2.0)
	near(s.fighters[1].lp, 100.0 - 16.0 * 0.45, 0.01)

func test_split_copies_vanish_and_respect_the_cap() -> void:
	var s := duel(Powers.SPLIT, 10.0)
	s.fighters[1].pos = Vector3(0, 0, -7)
	give(s, 0)
	use(s)
	toss(s, 0, 3.0)
	eq(s.items.size(), 1, "only the original stays")
	while s.items.size() < Tuning.MAX_ITEMS:
		s.spawn_item(Item.STONE, Vector3(9, 0, -6))
	s.fighters[0].cool_t = 0.0
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.items[0].pos = Vector3(-5.5, 0, 0)
	s.step({0: inp(0, 0, true)}, DT)
	use(s)
	s.step({0: inp(0, 0, true)}, DT)
	check(s.items.size() <= Tuning.MAX_ITEMS, "cap")

func test_split_stays_armed_when_throwing_a_player() -> void:
	var s := duel(Powers.SPLIT, 1.2)
	s.step({0: inp(0, 0, true)}, DT)
	use(s)
	s.step({0: inp(0, 0, true)}, DT)
	check(s.fighters[0].armed and s.fighters[1].thrown, "kept")

func test_explosive_blows_up_on_player_and_on_ground() -> void:
	for gap in [5.0, 40.0]:
		var s := duel(Powers.EXPLOSIVE, 5.0)
		if gap > 20.0:
			s.fighters[1].pos = Vector3(0, 0, -7)
		var it := give(s, 0)
		use(s)
		var ev := toss(s, 0, 2.0)
		check(has(ev, "explode") and s.item(it.id) == null, "gap %s" % gap)

func test_freeze_slows_by_half_for_three_seconds() -> void:
	var s := duel(Powers.FREEZE)
	give(s, 0)
	use(s)
	toss(s, 0, 1.2)
	var f := s.fighters[1]
	check(f.slow_t > 1.5, "slowed")
	f.pos = Vector3(-6, 0, 0)
	run(s, 0.5, {1: inp(1, 0)})
	near(Vector2(f.vel.x, f.vel.z).length(), Tuning.RUN_SPEED * 0.5, 0.05)
	run(s, 2.5)
	near(f.slow_t, 0.0)

func test_blink_moves_five_metres_but_never_past_the_edge() -> void:
	var s := duel(Powers.BLINK, 9.0)
	use(s)
	near(s.fighters[0].pos.x, -1.0, 0.1)
	near(s.fighters[0].cool_t, 6.0, 0.05)
	for a in 16:
		var t := duel(Powers.BLINK)
		t.fighters[0].pos = Vector3(10.5, 0, 6.5)
		t.fighters[0].facing = a * TAU / 16.0
		use(t)
		check(t.arena.has_floor(t.fighters[0].pos.x, t.fighters[0].pos.z), "angle %d" % a)

func test_iron_grip_reaches_further_and_holds_longer() -> void:
	var s := duel(Powers.GRIP, 2.6)
	s.step({0: inp(0, 0, true)}, DT)
	eq(s.fighters[0].held_fighter, 1)
	run(s, 3.6)
	eq(s.fighters[1].held_by, 0, "still held")
	run(s, 0.6)
	eq(s.fighters[1].held_by, -1, "free after 4 s")
	var plain := duel(Powers.BLINK, 2.6)
	plain.step({0: inp(0, 0, true)}, DT)
	eq(plain.fighters[0].held_fighter, -1)

func test_magnet_catch_takes_the_throw_unharmed() -> void:
	var s := duel(Powers.NONE, 5.0)
	s.fighters[1].power = Powers.CATCH
	var it := give(s, 0, Item.ROCKET)
	s.step({0: inp(0, 0, true)}, DT)
	use(s, 1)
	run(s, 0.6)
	eq(s.fighters[1].held_item, it.id)
	near(s.fighters[1].lp, 100.0)
	eq(it.state, Item.HELD)

func test_shield_bounces_the_throw_back() -> void:
	var s := duel(Powers.NONE, 4.0)
	s.fighters[1].power = Powers.SHIELD
	give(s, 0, Item.ROCKET)
	s.step({0: inp(0, 0, true)}, DT)
	use(s, 1)
	run(s, 1.5)
	near(s.fighters[1].lp, 100.0)
	near(s.fighters[0].lp, 75.0)

func test_shield_blocks_grabs() -> void:
	var s := duel(Powers.NONE, 1.2)
	s.fighters[1].shield_t = 1.0
	s.step({0: inp(0, 0, true)}, DT)
	eq(s.fighters[0].held_fighter, -1)

func test_quake_drops_grounded_players_only() -> void:
	var s := duel(Powers.QUAKE, 3.0, 4)
	s.fighters[2].pos = Vector3(-6, 1.2, 2)
	s.fighters[2].grounded = false
	s.fighters[3].pos = Vector3(3, 0, 0)
	give(s, 1)
	use(s)
	check(s.fighters[1].stun_t > 0.5, "knocked down")
	near(s.fighters[2].stun_t, 0.0, 0.001, "jumped over it")
	near(s.fighters[3].stun_t, 0.0, 0.001, "out of range")
	near(s.fighters[1].lp, 100.0)

func test_powers_do_nothing_while_held_or_stunned() -> void:
	for p in Powers.COUNT:
		var s := duel(p)
		s.fighters[0].stun_t = 0.5
		var x := s.fighters[0].pos
		use(s)
		check(s.fighters[0].cool_t <= 0.0 and not s.fighters[0].armed and s.fighters[0].pos.distance_to(x) < 0.01, "power %d" % p)
