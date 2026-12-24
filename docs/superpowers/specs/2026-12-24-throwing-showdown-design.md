# Throwing Showdown: design and build plan

## Context

A new local-multiplayer party brawler, starting from an empty folder. Up to 8 players share an arena, pick up objects *and each other*, and throw them. LP hits 0 = game over; last one standing wins. It must play well with a controller or a touchscreen, on desktop and phones.

**You decided**
- Each player uses their own device over the same Wi-Fi or hotspot (no split or shared screen)
- 3D view, angled from above
- Falling off costs LP, then the player respawns
- Power Throw hits harder, but its recoil knocks back the thrower and anyone near them
- Godot app; optional bots; 10 powers

**Approaches considered**
- **Godot app (chosen):** a phone can host, no internet needed, reuses Road Fight code. No iPhone version for now.
- **Browser game:** no install and iPhones work, but every session needs a PC as server.
- **Godot + web join:** widest reach, but two network paths and certificate problems on a LAN.

**Not in v1:** iPhone/macOS, online play, several players on one device, accounts, Play Store release, extra arenas.

## Game rules

All numbers are my starting values. They live in `src/core/tuning.gd` for easy balancing.

**Flow:** Title → Host or Join → Lobby (name, colour, power, ready; host sets 0–7 bots) → 3 s countdown → Battle → Results → Rematch (back to lobby, so powers can change).

**Battle**
- 100 LP. Arena about 24 × 16 m, open edges, a few low blocks as cover.
- Falling: −30 LP, then respawn near the centre with 2 s protection. At 0 LP: out, and spectating.
- **Grab** takes the nearest object or enemy in front. Press again to throw where you face, with slight aim assist.
- A grabbed enemy drops their item and mashes any button to escape (about 2.5 s without mashing). After escaping or being thrown, they can't be grabbed for 1 s.
- A thrown player takes 12 damage on impact, as does anyone they hit. Thrown over the edge, they take fall damage instead.
- Objects respawn at random free spots, at most 24 at once.
- **Sudden death (my addition):** after 3 minutes the outer floor crumbles inward, so matches always end. If the last players go out on the same tick, it is a draw.

| Object | Behaviour | Damage |
|---|---|---|
| Stone | Light, fast, long range | 10 |
| Box | Medium, breaks on hit | 16 |
| Barrel | Slow to carry, rolls on after landing, big knockback | 22 |
| Rocket | Flies straight, explodes on contact | 25 direct, less in the blast |
| Bomb | 3 s fuse starts at pickup, so it can be thrown back | 30 at centre |

**Powers:** one per player, on a cooldown. "Next throw" powers are armed by the power button.

| Power | Effect | Cooldown |
|---|---|---|
| Homing Throw | Next throw curves toward the nearest enemy ahead | 8 s |
| Power Throw | Next throw: 1.8× damage and speed. Recoil shoves the thrower back and pushes everyone within 3 m | 8 s |
| Split Throw | Next throw becomes 3 projectiles at 45% damage. A held player isn't split; they are thrown normally and the power stays armed | 8 s |
| Explosive Touch | Next throw explodes on impact | 10 s |
| Freeze Throw | Next throw slows its target by 50% for 3 s | 9 s |
| Blink | 5 m dash-teleport; never past the edge | 6 s |
| Iron Grip | Passive: 1.8× grab reach on enemies, and escaping takes 1.6× longer | none |
| Magnet Catch | For 0.6 s, catch incoming objects into your hands | 6 s |
| Shield | 1.2 s bubble that bounces throws back | 10 s |
| Quake | Slam that knocks down players on the ground within 4 m | 10 s |

**Controls:** the on-screen hints follow whichever input was used last.

| | Move | Grab/Throw | Jump | Power | Pause |
|---|---|---|---|---|---|
| Controller | Left stick / D-pad | X | A | B or RT | Start |
| Touch | Floating stick, left half | Big button | Button | Button with cooldown ring | Top corner |
| Keyboard | WASD / arrows | J | Space | K | Esc |

Every menu works by touch, mouse, keyboard and controller focus. Pausing opens a menu but never freezes the match for others.

**Leaving:** a player who disconnects is out. If the host leaves, the match ends with a message. Late joiners wait in the lobby.

## Technical design

- **Pure simulation:** `src/core/` runs at a fixed 60 Hz in plain GDScript with no nodes or Godot physics. Simple shapes (capsules, spheres, boxes) and a seeded random generator. This makes it testable headless.
- **Host decides everything:** clients send inputs, never positions or damage. This differs from Road Fight, where clients own their movement, because grabbing and shoving need one referee.
- **Responsive on clients:** each client predicts its own movement, then corrects by replaying unacknowledged inputs. Other players and objects are drawn about 100 ms behind with interpolation. Button presses are sent as counters so a lost packet can't drop a throw.
- **Traffic:** 30 Hz binary snapshots, kept under 1,200 bytes with 8 players and 24 objects. Hits, KOs and results go as reliable events. The host checks and clamps all incoming data.
- **Look and sound:** colourful low-poly characters and props built from code, with name tags, player colours plus distinct shapes, blob shadows under airborne things, and synthesized sound. No third-party assets.
- **Camera:** fixed angle, gently framing the living players, with your own character always visible.

### Reused from `~/Projects/road_fight` (copied; that project is not modified)

| Source | Use |
|---|---|
| `src/net/discovery.gd` | LAN discovery nearly as is; new magic string, UDP port 47720 |
| `src/net/session.gd` | Lobby, version check and disconnect patterns; port 47721; match sync rewritten |
| `src/game/input_ctrl.gd` | Multi-touch handling pattern; stick and controller support are new |
| `src/ui/ui_kit.gd`, `screen.gd`, `src/game/sfx.gd`, `tools/gen_audio.py` | UI, sound playback and synthesis patterns |
| `tests/run_tests.gd`, `test_case.gd`, `tools/{test,lint,net_test}.sh`, `lint.gd` | Test harness |
| `tools/build_android.sh`, `docs/ANDROID-CUSTOMIZATIONS.md` | Debug APK build, multicast lock, refresh rate |

### Files to create

- `project.godot`, `export_presets.cfg` (Android, Windows, Linux), `scenes/{menu,lobby,match,results}.tscn`
- `src/core/`: `tuning`, `arena`, `fighter`, `item`, `powers`, `match_sim`, `bot`, `net_codec`
- `src/net/`: `discovery`, `session`, `predictor`
- `src/game/`: `game_state` (autoload), `match`, `fighter_view`, `item_view`, `arena_view`, `camera_rig`, `input_ctrl`, `hud`, `fx`, `sfx`
- `src/ui/`: `ui_kit`, `menu`, `lobby`, `results`, `settings`
- `tests/test_*.gd` and `tools/`

## Build order

Rules and network code are written test-first. Each step ends with passing tests and a commit.

1. **Setup:** `git init`, `.gitignore` (builds, keys, `.godot`), project, test harness. Save this design to `docs/superpowers/specs/2026-12-24-throwing-showdown-design.md`.
2. **Core rules:** movement, jumping, edges, falling, LP, respawn, objects, throwing, grabbing and escaping, win/draw, sudden death.
3. **Playable solo:** arena, characters, camera, HUD, all three input types, simple bots. **Checkpoint: you try the feel before networking goes in.**
4. **Powers:** all 10, with tests, effects and bot use.
5. **LAN:** discovery, join by list or typed IP, lobby, snapshots, prediction, disconnects.
6. **Polish:** menus, controller focus, sound, hit effects, vibration, settings, results and rematch.
7. **Builds:** Linux, Windows and Android debug APK, plus a README with how to play and host.

## Verification

- `tools/test.sh`: every rule, object and power; codec round trips and packet size; malformed input rejected; prediction matches the host under simulated delay and loss.
- `tools/test.sh slow`: many full 8-bot matches with varied seeds. Each must end, with no invalid positions and no power winning far more than its share.
- `tools/net_test.sh`: 1 host + 7 clients as separate processes play a full match and agree on the result. Also covers a client quitting, the host quitting, and a late join.
- **Visual:** run the desktop build and screenshot each screen at 16:9, 20:9 phone and 4:3 tablet sizes. Test touch with simulated events, and the APK in the Android emulator if a system image runs.
- **Needs you:** real controller feel, touch comfort and frame rate on real phones, and Wi-Fi with several devices. I'll report these as untested until you've tried them.

**Known risk:** a firewall on a hosting PC may block other devices. The README will cover UDP 47720–47721. I won't change your firewall; I'll give you the command if it's needed.


## Changes after the first playtest (2026-12-24)

Feedback: too fast, grabbing felt instant, arena too small; wanted more stages, dangers and customization.

- **Pace:** slower running and throws. Grab = reach, then lift; throw = wind-up. Heavier things take longer. Hits interrupt.
- **Stages:** seven, six of them 36 x 24 m (Broken Isles, Frozen Lake and Storm Deck are cut-out shapes of that size).
  Hazards: lava, ice, holes, spikes, belts, lightning. Always announced or visible beforehand.
- **Camera:** follows you closely, with edge arrows toward others; shows everyone once you are out.
- **Characters:** hat, face, back item, skin and colour. Cosmetic only.
- `src/core/tuning.gd` holds the current numbers; they replace the ones above.
