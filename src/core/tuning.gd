class_name Tuning
## Every balance number in one place. Units: metres, seconds, LP.

const TICK := 1.0 / 60.0         # the simulation always advances by exactly this
const MAX_PLAYERS := 8
const COUNTDOWN := 3.0
const GRAVITY := 22.0

# fighters
const START_LP := 100.0
const RADIUS := 0.5
const HEIGHT := 1.7
const RUN_SPEED := 6.5
const ACCEL_GROUND := 60.0
const ACCEL_AIR := 22.0
const JUMP_SPEED := 8.5
const FALL_DAMAGE := 30.0
const FALL_Y := -8.0
const RESPAWN_TIME := 1.0
const RESPAWN_HEIGHT := 5.0
const PROTECT_TIME := 2.0
const MERCY_TIME := 1.0         # no further damage right after a hit
const CREDIT_TIME := 5.0        # a fall counts for whoever hit you this recently

# grabbing
const GRAB_REACH_ITEM := 1.7
const GRAB_REACH_FIGHTER := 1.6
const GRAB_CONE := 0.2          # minimum dot product with facing
const CARRY_Y := 1.75
const ESCAPE_TIME := 2.5
const MASH_VALUE := 0.09        # share of the escape removed per button press
const NOGRAB_TIME := 1.0
const CARRY_FIGHTER_SPEED := 0.8

# throwing
const THROW_FIGHTER_SPEED := 9.0
const THROW_FIGHTER_UP := 4.5
const THROWN_DAMAGE := 12.0
const KNOCKDOWN_TIME := 0.55
const ASSIST_RANGE := 14.0
const ASSIST_CONE := deg_to_rad(16.0)
const ASSIST_TURN := deg_to_rad(10.0)

# objects: indexed by Item kind (stone, box, barrel, rocket, bomb)
const ITEM_RADIUS := [0.28, 0.45, 0.5, 0.3, 0.36]
const ITEM_DAMAGE := [10.0, 16.0, 22.0, 25.0, 5.0]
const ITEM_KNOCK := [3.5, 5.5, 9.0, 6.5, 3.0]
const ITEM_SPEED := [20.0, 15.0, 12.0, 17.0, 12.0]
const ITEM_UP := [3.6, 3.6, 3.0, 0.0, 4.5]
const ITEM_CARRY := [1.0, 0.85, 0.65, 0.9, 0.95]
const ITEM_WEIGHT := [5, 4, 2, 2, 2]      # spawn likelihood
const MAX_ITEMS := 24
const ITEM_RESPAWN := 1.3
const ROCKET_LIFE := 3.0
const ROCKET_BLAST := 2.6
const ROCKET_BLAST_DAMAGE := 16.0
const BOMB_FUSE := 3.0
const BOMB_BLAST := 3.6
const BOMB_BLAST_DAMAGE := 30.0

# powers
const POWER_MULT := 1.8
const RECOIL := 8.0
const RECOIL_REACH := 3.0
const SPLIT_SHARE := 0.45
const SPLIT_ANGLE := deg_to_rad(13.0)
const HOMING_TURN := 3.6        # radians per second
const HOMING_CONE := deg_to_rad(70.0)
const SLOW_TIME := 3.0
const SLOW_MULT := 0.5
const BLINK_DIST := 5.0
const GRIP_REACH := 1.8
const GRIP_HOLD := 1.6
const CATCH_TIME := 0.6
const CATCH_REACH := 0.8
const SHIELD_TIME := 1.2
const QUAKE_REACH := 4.0
const QUAKE_STUN := 0.9

# sudden death
const SUDDEN_DEATH_AT := 180.0
const RING_EVERY := 12.0
const RING_WARN := 3.0
