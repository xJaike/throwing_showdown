extends "res://tests/test_case.gd"
## Shared helpers for simulation tests.

const DT := 1.0 / 60.0

func make(n := 2) -> MatchSim:
	return MatchSim.bare(n)

func run(s: MatchSim, secs: float, inputs := {}) -> Array:
	var ev := []
	for i in int(round(secs * 60.0)):
		ev.append_array(s.step(inputs, DT))
	return ev

func inp(x := 0.0, z := 0.0, grab := false, jump := false, power := false) -> Dictionary:
	return {"x": x, "z": z, "grab": grab, "jump": jump, "power": power}

## Presses grab and lets the whole action (reach and lift, or wind-up and throw) play out.
func act(s: MatchSim, id: int, x := 0.0, z := 0.0) -> Array:
	var ev := s.step({id: inp(x, z, true)}, DT)
	for i in 120:
		if s.fighters[id].act == Fighter.IDLE:
			break
		ev.append_array(s.step({}, DT))
	return ev

func has(ev: Array, type: String) -> bool:
	return ev.any(func(e): return e.e == type)
