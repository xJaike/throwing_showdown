class_name Stages
## Stage maps. One character is one 2 m tile:
##   # floor   . hole   B low block   H high block   L lava   I ice
##   S T spikes (alternating)   < > ^ v conveyor belts

const RANDOM := -1
const LIST := [
	{"name": "Sky Plaza", "text": "Wide open. No tricks.", "map": [
		"##################",
		"##################",
		"###BB########BB###",
		"###B##########B###",
		"########HH########",
		"##################",
		"##################",
		"########HH########",
		"###B##########B###",
		"###BB########BB###",
		"##################",
		"##################"]},
	{"name": "Lava Forge", "text": "Lava burns anyone who touches it. Throw them in.", "map": [
		"##################",
		"##################",
		"###LL###BB###LL###",
		"###LL########LL###",
		"##################",
		"#B#####LLLL#####B#",
		"#B#####LLLL#####B#",
		"##################",
		"###LL########LL###",
		"###LL###BB###LL###",
		"##################",
		"##################"]},
	{"name": "Frozen Lake", "text": "Slippery ice around holes in the lake.", "map": [
		"..##############..",
		".################.",
		"###IIIIIIIIIIII###",
		"##IIIIIIIIIIIIII##",
		"##III..IIII..III##",
		"##IIIIIBIIBIIIII##",
		"##IIIIIBIIBIIIII##",
		"##III..IIII..III##",
		"##IIIIIIIIIIIIII##",
		"###IIIIIIIIIIII###",
		".################.",
		"..##############.."]},
	{"name": "Broken Isles", "text": "Islands and narrow bridges. Mind the gaps.", "map": [
		"#####..####..#####",
		"#####..####..#####",
		"##B############B##",
		"#####..####..#####",
		"..##...####...##..",
		"..######BB######..",
		"..######BB######..",
		"..##...####...##..",
		"#####..####..#####",
		"##B############B##",
		"#####..####..#####",
		"#####..####..#####"]},
	{"name": "Trap Factory", "text": "Spikes spring up on a rhythm. Belts drag you along.", "map": [
		"##################",
		"#>>>>>>>>>>>>>>>>#",
		"##################",
		"###SS###BB###SS###",
		"###SS########SS###",
		"######TT##TT######",
		"######TT##TT######",
		"###SS########SS###",
		"###SS###BB###SS###",
		"##################",
		"#<<<<<<<<<<<<<<<<#",
		"##################"]},
	{"name": "Storm Deck", "text": "Lightning strikes the marked circles. Keep moving.", "storm": true, "map": [
		"....##########....",
		"..##############..",
		".################.",
		".###B########B###.",
		"##################",
		"#######B##B#######",
		"#######B##B#######",
		"##################",
		".###B########B###.",
		".################.",
		"..##############..",
		"....##########...."]},
	{"name": "Small Yard", "text": "A tight arena for two or three players.", "map": [
		"############",
		"############",
		"###B####B###",
		"############",
		"############",
		"###B####B###",
		"############",
		"############"]},
]
const YARD := 6

static func clean(i: int) -> int:
	return clampi(i, RANDOM, LIST.size() - 1)

static func title(i: int) -> String:
	return "Random stage" if i < 0 else LIST[i].name
