class_name Powers
## The ten powers. Effects live in MatchSim; numbers live in Tuning.

enum { HOMING, POWER, SPLIT, EXPLOSIVE, FREEZE, BLINK, GRIP, CATCH, SHIELD, QUAKE }
const NONE := -1
const COUNT := 10
const THROWS := [HOMING, POWER, SPLIT, EXPLOSIVE, FREEZE]     # these arm the next throw

const INFO := [
	{"name": "Homing Throw", "short": "HOMING", "cd": 8.0, "color": "#ff7ac0", "text": "Your next throw curves toward an enemy."},
	{"name": "Power Throw", "short": "POWER", "cd": 8.0, "color": "#ff5a3c", "text": "Next throw hits far harder, but the recoil shoves you and anyone close."},
	{"name": "Split Throw", "short": "SPLIT", "cd": 8.0, "color": "#ffd23f", "text": "Your next throw becomes three lighter ones."},
	{"name": "Explosive Touch", "short": "EXPLODE", "cd": 10.0, "color": "#ff9a2e", "text": "Your next throw explodes on impact."},
	{"name": "Freeze Throw", "short": "FREEZE", "cd": 9.0, "color": "#7fdcff", "text": "Your next throw slows whoever it hits."},
	{"name": "Blink", "short": "BLINK", "cd": 6.0, "color": "#b98cff", "text": "Teleport a short way. Never past the edge."},
	{"name": "Iron Grip", "short": "GRIP", "cd": 0.0, "color": "#c0c8d8", "text": "Always on: grab enemies from further, and hold them longer."},
	{"name": "Magnet Catch", "short": "CATCH", "cd": 6.0, "color": "#58e0a0", "text": "Snatch an incoming object out of the air."},
	{"name": "Shield", "short": "SHIELD", "cd": 10.0, "color": "#8fb8ff", "text": "A brief bubble that bounces throws back."},
	{"name": "Quake", "short": "QUAKE", "cd": 10.0, "color": "#d09a5a", "text": "Slam the ground and knock down everyone near."},
]

static func color(p: int) -> Color:
	return Color(INFO[p].color) if p >= 0 and p < COUNT else Color.WHITE
