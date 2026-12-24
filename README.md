# Throwing Showdown

Local multiplayer brawler for up to 8 players: grab rocks, rockets, bombs or each other, and throw.
Built with Godot 4.7.2 (`~/Tools/godot/godot`).

**Status:** playable solo against bots. Powers, Wi-Fi multiplayer, sound and phone builds come next.
Design: [`docs/superpowers/specs/2026-12-24-throwing-showdown-design.md`](docs/superpowers/specs/2026-12-24-throwing-showdown-design.md)

```bash
~/Tools/godot/godot --path .   # play
tools/check.sh                 # every test, in parallel
```

| | Move | Grab / Throw | Jump | Menu |
|---|---|---|---|---|
| Controller | Left stick / D-pad | X | A | Start |
| Keyboard | WASD / arrows | J | Space | Esc |
| Touch | Left half of the screen | Big button | JUMP | Top corner |

Balance numbers live in `src/core/tuning.gd`.
