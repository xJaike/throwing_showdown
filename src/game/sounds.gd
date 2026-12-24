class_name Sounds
## Which sound each match event makes: event -> [sound, volume in dB]. Plain data, so tests can read it.

const EVENTS := {
	"go": ["go", -2.0], "throw": ["throw", -4.0], "hit": ["hit", 0.0], "explode": ["explode", 2.0],
	"break": ["break", -3.0], "burn": ["burn", -2.0], "bolt": ["bolt", 0.0], "land": ["land", -10.0],
	"escape": ["escape", -3.0], "fall": ["fall", -3.0], "power": ["power", -5.0], "blink": ["blink", -4.0],
	"quake": ["quake", 1.0], "recoil": ["recoil", -1.0], "bounce": ["bounce", -3.0], "catch": ["catch", -2.0],
	"respawn": ["respawn", -6.0], "ko": ["ko", 1.0], "warn_ring": ["alarm", -4.0], "ring": ["crumble", 0.0],
	"over": ["win", 0.0], "pickup": ["pickup", -5.0], "grab_fighter": ["grab", -2.0], "miss": ["miss", -8.0],
}
## Reach and wind-up are heard when the fighter starts moving (no network delay); items appear silently.
const SILENT := ["reach", "windup", "spawn"]
## Heard at full volume wherever it happens.
const GLOBAL := ["go", "warn_ring", "ring", "over", "ko"]
const OTHERS := ["reach", "windup", "spikes", "count", "ui"]

## Volume lost at distance d (metres).
static func falloff(d: float) -> float:
	return -clampf((d - 4.0) * 1.1, 0.0, 30.0)
