extends "res://tests/sim_case.gd"
## Codec, input queue, prediction and interpolation, including lag and packet loss.

func busy_sim() -> MatchSim:
	var roster := []
	for i in 8:
		roster.append({"name": str(i), "power": i})
	var s := MatchSim.create(roster, 9)
	while s.items.size() < Tuning.MAX_ITEMS:
		s.spawn_item(s.items.size() % 5, Vector3(randf_range(-9, 9), 1, 0))
	run(s, 4.0, {0: inp(1, 0, true), 1: inp(0, 1), 2: inp(-1, 0, true)})
	return s

func test_snapshot_round_trip_and_size() -> void:
	var s := busy_sim()
	while s.items.size() < Tuning.MAX_ITEMS:
		s.spawn_item(0, Vector3(1, 1, 0))
	s.fighters[3].slow_t = 2.5
	s.fighters[3].cool_t = 7.5
	s.fighters[4].lp = 33.33
	var data := NetCodec.pack(s, 1234)
	check(data.size() <= NetCodec.MAX_PACKET, "size %d" % data.size())
	var u := NetCodec.unpack(data)
	eq(u.tick, 1234)
	eq(u.fighters.size(), 8)
	eq(u.items.size(), s.items.size())
	for i in 8:
		var a := s.fighters[i]
		var b: Fighter = u.fighters[i]
		check(a.pos.distance_to(b.pos) < 0.01 and a.vel.distance_to(b.vel) < 0.01, "motion")
		near(angle_difference(a.facing, b.facing), 0.0, 0.001)
		for k in ["grounded", "out", "held_item", "held_fighter", "held_by", "armed", "thrown", "kos"]:
			eq(b.get(k), a.get(k), k)
		near(a.lp, b.lp, 0.01)
	near(u.fighters[3].slow_t, 2.5, 0.02)
	near(u.fighters[3].cool_t, 7.5, 0.06)
	for i in s.items.size():
		eq(u.items[i].id, s.items[i].id)
		eq(u.items[i].state, s.items[i].state)

func test_malformed_packets_are_rejected() -> void:
	var good := NetCodec.pack(busy_sim(), 5)
	eq(NetCodec.unpack(PackedByteArray()), {})
	for n in [1, 17, 40, good.size() - 1]:
		eq(NetCodec.unpack(good.slice(0, n)), {}, "cut to %d" % n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for k in 300:
		var junk := PackedByteArray()
		junk.resize(rng.randi_range(0, 700))
		for i in junk.size():
			junk[i] = rng.randi() & 255
		NetCodec.unpack(junk)
		NetCodec.unpack_inputs(junk.slice(0, rng.randi_range(0, 40)))
	eq(NetCodec.unpack_inputs(PackedByteArray([1, 2, 3])), [])

func test_press_survives_lost_packets() -> void:
	var p := Predictor.new()
	var q := InputQueue.new()
	var s := make()
	var presses := 0
	for i in 60:
		var pkt := p.step(s.fighters[0], inp(1, 0, i == 10 or i == 30), s.arena, DT)
		if i < 9 or i > 20:         # 12 packets in a row lost, including the press
			q.add(NetCodec.unpack_inputs(pkt))
		if q.next().grab:
			presses += 1
	eq(presses, 2)

func test_queue_ignores_duplicates_and_old_packets() -> void:
	var q := InputQueue.new()
	var f := {"seq": 5, "x": 1.0, "z": 0.0, "c": [1, 0, 0]}
	q.add([f])
	q.add([f])
	q.add([{"seq": 3, "x": 0.0, "z": 0.0, "c": [0, 0, 0]}])
	check(q.next().grab, "first")
	check(not q.next().grab, "no repeat")
	eq(q.ack, 5)

func test_silent_client_stops_walking() -> void:
	var q := InputQueue.new()
	q.add([{"seq": 1, "x": 1.0, "z": 0.0, "c": [0, 0, 0]}])
	for i in 30:
		q.next()
	near(q.next().x, 0.0)

## Host and client in one process with a lossy, delayed, jittery link between them.
func link(delay: int, loss: float, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var host := make()
	var client := make()
	host.fighters[1].pos = Vector3(8, 0, 0)
	for s in [host, client]:
		s.fighters[0].pos = Vector3(-8, 0, 0)
	var q := InputQueue.new()
	var p := Predictor.new()
	var rep := Replica.new()
	var up := []
	var down := []
	var worst := 0.0
	var jump_worst := 0.0
	var last_seen := client.fighters[0].pos
	var last_other := Vector3.INF
	for t in 600:
		var a := t * 0.035
		var stick := inp(cos(a), sin(a), false, t % 97 == 0) if t < 540 else inp()
		var pkt := p.step(client.fighters[0], stick, client.arena, DT)
		if rng.randf() >= loss:
			up.append([t + delay + rng.randi_range(0, 2), pkt])
		for m in up.filter(func(m): return m[0] <= t):
			q.add(NetCodec.unpack_inputs(m[1]))
		up = up.filter(func(m): return m[0] > t)
		host.step({0: q.next(), 1: inp(-cos(a), sin(a * 0.7))}, DT)
		if t % 2 == 0 and rng.randf() >= loss:
			down.append([t + delay + rng.randi_range(0, 2), NetCodec.pack(host, t), q.ack])
		for m in down.filter(func(m): return m[0] <= t):
			var s := NetCodec.unpack(m[1])
			if rep.add(s):
				p.reconcile(client.fighters[0], s.fighters[0], m[2], client.arena, DT)
		down = down.filter(func(m): return m[0] > t)
		rep.advance(client, 0)
		var seen := client.fighters[0].pos + p.error
		worst = maxf(worst, seen.distance_to(last_seen))
		last_seen = seen
		var o := client.fighters[1].pos
		if last_other.is_finite() and t > 60:
			jump_worst = maxf(jump_worst, o.distance_to(last_other))
		last_other = o
	return {"gap": client.fighters[0].pos.distance_to(host.fighters[0].pos), "step": worst, "other": jump_worst,
		"other_gap": client.fighters[1].pos.distance_to(host.fighters[1].pos)}

func test_prediction_matches_host_on_a_clean_link() -> void:
	var r := link(2, 0.0, 1)
	check(r.gap < 0.05, "final gap %s" % r.gap)
	check(r.step < 0.25, "smooth %s" % r.step)

func test_prediction_survives_lag_jitter_and_loss() -> void:
	for k in 4:
		var r := link(4 + k, 0.15, k + 5)
		check(r.gap < 0.1, "final gap %s" % r)
		check(r.step < 0.45, "your fighter jumped %s" % r)
		check(r.other < 0.5, "the other fighter jumped %s" % r)

func test_profiles_are_cleaned() -> void:
	var p := NetSession.clean_profile({"name": "  A\n\tveryveryverylongname ", "color": 99, "power": -4, "ready": "yes"})
	check(p.name.length() <= 12 and not p.name.contains("\n"), p.name)
	eq(p.color, 7)
	eq(p.power, 0)
	eq(p.ready, false)
	eq(NetSession.clean_profile({"name": [], "color": {}, "power": NAN}).color, 0)
	eq(NetSession.clean_profile({"name": "   "}).name, "Player")

func test_roster_has_unique_colours_and_fits() -> void:
	var g: GDScript = load("res://src/game/game_state.gd")
	var r: Array = g.build_roster([{"name": "a", "color": 3, "power": 1}, {"name": "b", "color": 0, "power": 2}], 7)
	eq(r.size(), 8)
	var c := {}
	for e in r:
		c[e.color] = true
	eq(c.size(), 8)
