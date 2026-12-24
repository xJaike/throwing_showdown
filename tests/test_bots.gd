extends "res://tests/sim_case.gd"
## Computer players finish real matches without breaking the rules.

func play(seed_value: int, n := 8, stage := Stages.YARD) -> Dictionary:
	var roster := []
	for i in n:
		roster.append({"name": Bot.NAMES[i], "is_bot": true, "power": (seed_value + i * 3) % Powers.COUNT})
	var s := MatchSim.create(roster, seed_value, stage)
	var bots := []
	for i in n:
		bots.append(Bot.new(seed_value * 100 + i))
	var count := {}
	for t in 300 * 60:
		var inputs := {}
		for f in s.fighters:
			inputs[f.id] = bots[f.id].think(s, f, DT)
		for e in s.step(inputs, DT):
			count[e.e] = count.get(e.e, 0) + 1
		for f in s.fighters:
			if not f.pos.is_finite() or f.pos.length() > 80.0 and f.active():
				check(false, "bad position %s" % f.pos)
				return {}
			if f.held_by >= 0 and s.fighters[f.held_by].held_fighter != f.id:
				check(false, "broken hold")
				return {}
		if s.over:
			break
	return {"over": s.over, "time": s.time, "winner": s.winner, "powers": s.fighters.map(func(f): return f.power), "count": count}

func test_bot_match_ends_with_action() -> void:
	var r := play(3)
	check(r.over, "ends")
	check(r.count.get("throw", 0) > 20 and r.count.get("hit", 0) > 15 and r.count.get("grab_fighter", 0) > 0, str(r))

func test_slow_every_stage_plays_out() -> void:
	for st in Stages.LIST.size():
		for k in 2:
			var r := play(k * 9 + st, 8 if k == 0 else 3, st)
			check(r.get("over", false), "%s ends" % Stages.LIST[st].name)
			var c: Dictionary = r.count
			print("    %-13s n=%d %3.0fs hits=%d falls=%d grabs=%d burns=%d bolts=%d" % [Stages.LIST[st].name, 8 if k == 0 else 3, r.time,
				c.get("hit", 0), c.get("fall", 0), c.get("grab_fighter", 0), c.get("burn", 0), c.get("bolt", 0)])
