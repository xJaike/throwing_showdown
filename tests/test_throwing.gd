extends "res://tests/sim_case.gd"
## Objects, grabbing, throwing and escaping.

func duel(gap := 5.0) -> MatchSim:
	var s := make()
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0        # +x
	s.fighters[1].pos = Vector3(-6 + gap, 0, 0)
	return s

func give(s: MatchSim, id: int, kind: int) -> Item:
	var it := s.spawn_item(kind, s.fighters[id].pos + Vector3(0.6, 0, 0))
	s.step({id: inp(0, 0, true)}, DT)
	return it

func throw_it(s: MatchSim, id: int, secs := 1.5) -> Array:
	var ev := s.step({id: inp(0, 0, true)}, DT)
	ev.append_array(run(s, secs))
	return ev

func test_pick_up_and_throw_stone_damages_enemy() -> void:
	var s := duel()
	var it := give(s, 0, Item.STONE)
	eq(s.fighters[0].held_item, it.id)
	var ev := throw_it(s, 0)
	near(s.fighters[1].lp, 90.0)
	near(s.fighters[0].lp, 100.0)
	check(has(ev, "throw") and has(ev, "hit"), "events")
	eq(s.fighters[0].held_item, -1)

func test_damage_per_object() -> void:
	for row in [[Item.BOX, 84.0], [Item.BARREL, 78.0], [Item.ROCKET, 75.0]]:
		var s := duel(4.0)
		give(s, 0, row[0])
		throw_it(s, 0)
		near(s.fighters[1].lp, row[1], 0.01, "kind %d" % row[0])

func test_box_breaks_and_rocket_explodes() -> void:
	for k in [Item.BOX, Item.ROCKET]:
		var s := duel(4.0)
		var it := give(s, 0, k)
		throw_it(s, 0)
		check(s.item(it.id) == null, "gone")

func test_rocket_flies_flat_and_blast_hurts_neighbours_less() -> void:
	var s := make(3)
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[1].pos = Vector3(3, 0, 0)
	s.fighters[2].pos = Vector3(3, 0, 1.7)
	give(s, 0, Item.ROCKET)
	throw_it(s, 0)
	near(s.fighters[1].lp, 75.0, 0.01, "direct")
	check(s.fighters[2].lp < 100.0 and s.fighters[2].lp > 75.0, "splash")

func test_bomb_fuse_starts_on_pickup_and_explodes() -> void:
	var s := duel(1.5)
	var it := s.spawn_item(Item.BOMB, Vector3(5, 0, -4))
	run(s, 5.0)
	check(s.item(it.id) != null, "untouched bomb is safe")
	it = give(s, 0, Item.BOMB)
	check(it.fuse > 0.0, "lit")
	var ev := run(s, Tuning.BOMB_FUSE + 0.1)
	check(has(ev, "explode"), "boom")
	check(s.fighters[0].lp <= 72.0, "holder is hurt")
	check(s.fighters[1].lp < 100.0, "neighbour is hurt")

func test_lit_bomb_can_be_thrown_back() -> void:
	var s := duel(3.0)
	var it := give(s, 0, Item.BOMB)
	throw_it(s, 0, 0.8)
	it.pos = s.fighters[1].pos + Vector3(0.3, 0, 0)
	it.vel = Vector3.ZERO
	it.state = Item.REST
	s.fighters[1].stun_t = 0.0
	var fuse := it.fuse
	s.step({1: inp(0, 0, true)}, DT)
	eq(s.fighters[1].held_item, it.id)
	check(it.fuse < fuse, "fuse keeps burning")

func test_barrel_carrier_is_slower() -> void:
	var s := duel(12.0)
	give(s, 0, Item.BARREL)
	run(s, 0.7, {0: inp(1, 0)})
	check(s.fighters[0].vel.x < Tuning.RUN_SPEED * 0.75, "slow")

func test_grab_prefers_nearest() -> void:
	var s := duel(1.4)
	s.spawn_item(Item.STONE, s.fighters[0].pos + Vector3(0.4, 0, 0))
	s.step({0: inp(0, 0, true)}, DT)
	check(s.fighters[0].held_item >= 0 and s.fighters[0].held_fighter == -1, "stone first")

func test_grab_enemy_drops_their_item_and_carries_them() -> void:
	var s := duel(1.2)
	s.fighters[1].facing = 0.0
	give(s, 1, Item.STONE)
	s.step({0: inp(0, 0, true)}, DT)
	eq(s.fighters[0].held_fighter, 1)
	eq(s.fighters[1].held_by, 0)
	eq(s.fighters[1].held_item, -1)
	run(s, 0.3, {0: inp(0, -1), 1: inp(1, 1)})
	near(s.fighters[1].pos.x, s.fighters[0].pos.x, 0.01, "carried")

func test_thrown_player_takes_12_and_cannot_be_regrabbed_at_once() -> void:
	var s := duel(1.2)
	s.step({0: inp(0, 0, true)}, DT)
	s.step({0: inp(0, 0, true)}, DT)
	check(s.fighters[1].thrown and s.fighters[1].nograb_t > 0.0, "flying")
	run(s, 1.5)
	near(s.fighters[1].lp, 88.0)
	check(not s.fighters[1].thrown, "landed")

func test_thrown_player_hurts_who_they_hit() -> void:
	var s := make(3)
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[1].pos = Vector3(-4.8, 0, 0)
	s.fighters[2].pos = Vector3(-2, 0, 0)
	s.step({0: inp(0, 0, true)}, DT)
	s.step({0: inp(0, 0, true)}, DT)
	run(s, 1.5)
	near(s.fighters[1].lp, 88.0)
	near(s.fighters[2].lp, 88.0)

func test_thrown_off_the_edge_takes_only_fall_damage() -> void:
	var s := make()
	s.fighters[0].pos = Vector3(9.5, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[1].pos = Vector3(10.6, 0, 0)
	s.step({0: inp(0, 0, true)}, DT)
	s.step({0: inp(0, 0, true)}, DT)
	run(s, 2.0)
	near(s.fighters[1].lp, 70.0)
	eq(s.fighters[0].kos, 0)

func test_escape_takes_2_5s_idle_and_less_when_mashing() -> void:
	var times := []
	for mash in [false, true]:
		var s := duel(1.2)
		s.step({0: inp(0, 0, true)}, DT)
		var t := 0
		while s.fighters[1].held_by >= 0 and t < 600:
			t += 1
			s.step({1: inp(0, 0, false, mash and t % 8 == 0)}, DT)
		times.append(t / 60.0)
		check(s.fighters[1].nograb_t > 0.9, "immune after escaping")
	near(times[0], 2.5, 0.1)
	check(times[1] < 1.6, "mashing helps: %s" % times[1])

func test_protected_and_immune_players_cannot_be_grabbed() -> void:
	for field in ["protect_t", "nograb_t"]:
		var s := duel(1.2)
		s.fighters[1].set(field, 1.0)
		s.step({0: inp(0, 0, true)}, DT)
		eq(s.fighters[0].held_fighter, -1, field)

func test_being_hit_drops_what_you_hold() -> void:
	var s := duel(4.0)
	var it := give(s, 1, Item.BOX)
	give(s, 0, Item.STONE)
	throw_it(s, 0)
	eq(s.fighters[1].held_item, -1)
	eq(it.holder, -1)

func test_holder_knocked_out_releases_captive() -> void:
	var s := make(3)
	s.fighters[0].pos = Vector3(-6, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[1].pos = Vector3(-4.8, 0, 0)
	s.step({0: inp(0, 0, true)}, DT)
	s.damage(s.fighters[0], 500.0, 2)
	run(s, 1.0)
	eq(s.fighters[1].held_by, -1)
	near(s.fighters[1].pos.y, 0.0)
	eq(s.fighters[2].kos, 1)

func test_fall_after_hit_credits_the_attacker() -> void:
	var s := make()
	s.fighters[1].lp = 25.0
	s.fighters[0].pos = Vector3(9.5, 0, 0)
	s.fighters[0].facing = 0.0
	s.fighters[1].pos = Vector3(10.6, 0, 0)
	s.step({0: inp(0, 0, true)}, DT)
	s.step({0: inp(0, 0, true)}, DT)
	run(s, 2.0)
	eq(s.fighters[0].kos, 1)

func test_thrown_from_the_middle_stays_on_the_arena() -> void:
	for a in 8:
		var s := make()
		s.fighters[0].pos = Vector3.ZERO
		s.fighters[0].facing = a * TAU / 8.0
		s.fighters[1].pos = s.fighters[0].forward() * 1.1
		s.step({0: inp(0, 0, true)}, DT)
		s.step({0: inp(0, 0, true)}, DT)
		run(s, 2.5)
		near(s.fighters[1].lp, 88.0, 0.01, "angle %d" % a)

func test_brief_mercy_after_a_hit() -> void:
	var s := make()
	s.damage(s.fighters[0], 10.0, 1)
	s.damage(s.fighters[0], 10.0, 1)
	near(s.fighters[0].lp, 90.0)
	run(s, Tuning.MERCY_TIME + 0.05)
	s.damage(s.fighters[0], 10.0, 1)
	near(s.fighters[0].lp, 80.0)

func test_aim_assist_is_slight() -> void:
	for row in [[0.8, true], [4.0, false]]:
		var s := duel(6.0)
		s.fighters[1].pos.z = row[0]
		give(s, 0, Item.STONE)
		throw_it(s, 0)
		eq(s.fighters[1].lp < 100.0, row[1], "offset %s" % row[0])

func test_objects_respawn_up_to_the_cap() -> void:
	var s := MatchSim.create([{"name": "a"}, {"name": "b"}], 3)
	for i in 120 * 60:
		s.step({}, DT)
		if s.items.size() > Tuning.MAX_ITEMS:
			check(false, "too many")
			break
	check(s.items.size() >= 6, "stocked")

func test_objects_leaving_the_arena_disappear() -> void:
	var s := make()
	var it := s.spawn_item(Item.STONE, Vector3(20, 2, 0))
	run(s, 3.0)
	check(s.item(it.id) == null, "gone")
