# Throwing Showdown

Local multiplayer brawler for up to 8 players: grab rocks, rockets, bombs or each other, and throw.
Built with Godot 4.7.2 (`~/Tools/godot/godot`).

Made by **Jake Side Quests**: [jakesidequests.com](https://jakesidequests.com) · [Facebook](https://www.facebook.com/JakeSideQuests)

**Download:** [latest release](https://github.com/xJaike/throwing_showdown/releases/latest) for Android, Windows and Linux.

**Status:** solo and Wi-Fi play work, with 10 powers, 7 stages, custom characters, sound and settings.
Design: [`docs/superpowers/specs/2026-12-24-throwing-showdown-design.md`](docs/superpowers/specs/2026-12-24-throwing-showdown-design.md)

```bash
~/Tools/godot/godot --path .   # play
tools/check.sh                 # every test, in parallel
tools/build.sh android         # build/ThrowingShowdown.apk (also: desktop, all)
tools/release.sh               # packages every platform into build/release/
```

| | Move | Grab / Throw | Jump | Power | Menu |
|---|---|---|---|---|---|
| Controller | Left stick / D-pad | X | A | B or RT | Start |
| Keyboard | WASD / arrows | J | Space | K | Esc |
| Touch | Left half of the screen | Big button | JUMP | Coloured button | Top corner |

## Stages

Maps are drawn as text in `src/core/stages.gd`, one character per 2 m tile: holes, blocks, lava, ice, spikes and
conveyor belts. To add a stage, add a map there and a colour theme in `src/game/arena_view.gd`.

## Playing over Wi-Fi

One device picks **Host a game**; the others pick **Join a game** on the same Wi-Fi or hotspot. No internet needed.
If a PC hosts and its firewall blocks others, the lobby offers **Allow connections** (ufw, firewalld and Windows Firewall;
your system asks for confirmation). It opens only UDP 47720-47721, only for the local network.
Everyone needs the same game version.

## Installing on a phone

Copy `build/ThrowingShowdown.apk` to the phone and open it; Android asks once to allow installing from that app.
It needs Android 7 or newer. It is signed with the private key in `keystore/` (not in Git). Keep a backup: updates must use the same key.
`tools/android/` holds two small additions to Godot's template: Wi-Fi discovery and high refresh rates.

## Sound

`python3 tools/gen_audio.py` synthesizes everything in `assets/audio/`. `src/game/sounds.gd` says which event plays what.

## How the network works

The host runs the only real simulation (`src/core/match_sim.gd`). Clients send inputs (`src/net/input_queue.gd`),
predict their own movement (`src/net/predictor.gd`) and show everyone else about 100 ms late (`src/net/replica.gd`).
Bump `NetCodec.VERSION` whenever messages or rules change.

Balance numbers live in `src/core/tuning.gd`.
