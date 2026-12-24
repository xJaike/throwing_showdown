extends SceneTree
## Plays 8-bot matches and prints "P power games wins" per power. Args: shard, shard count.
## 120 matches in total; 1 in 8 (12.5%) is a fair win rate.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var games := {}
	var wins := {}
	var k := int(a[0])
	while k < 120:
		var roster := []
		var bots := []
		for i in 8:
			roster.append({"name": str(i), "is_bot": true, "power": (k + i * 3) % Powers.COUNT})
			bots.append(Bot.new(k * 100 + i))
		var s := MatchSim.create(roster, k + 900, k % Stages.LIST.size())
		for t in 18000:
			var inputs := {}
			for f in s.fighters:
				inputs[f.id] = bots[f.id].think(s, f, Tuning.TICK)
			s.step(inputs, Tuning.TICK)
			if s.over:
				break
		for f in s.fighters:
			var n: String = Powers.INFO[f.power].short
			games[n] = games.get(n, 0) + 1
			wins[n] = wins.get(n, 0) + (1 if s.winner == f.id else 0)
		k += int(a[1])
	for n in games:
		print("P %s %d %d" % [n, games[n], wins[n]])
	quit()
