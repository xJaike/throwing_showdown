class_name Item
extends RefCounted
## A throwable object.

enum { STONE, BOX, BARREL, ROCKET, BOMB }
enum { REST, HELD, FLYING }
const KINDS := 5
const NAMES := ["Stone", "Box", "Barrel", "Rocket", "Bomb"]

var id := 0
var kind := STONE
var state := REST
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var holder := -1
var thrower := -1
var fuse := -1.0            # bombs: seconds left once lit
var age := 0.0              # seconds since thrown
var power := 1.0            # damage multiplier of the current throw
var mod := -1               # Powers id riding on the current throw
var target := -1            # homing target
var copy := false           # split copies vanish on landing
var hit_ids: Array[int] = []       # fighters already hit by this throw
var gone := false

func radius() -> float:
	return Tuning.ITEM_RADIUS[kind]
