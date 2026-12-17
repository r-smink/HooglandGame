# Progress

## M0 - Setup: done (2026-12-17)
- Godot 4.8 project with Jolt, strict warnings, named physics layers, Dutch translations
- GUT and pytest suites, one command for all checks
- Windows export with automatic smoke test (`.ps1` and `.sh`)
- Map pipeline skeleton with tested RD New projection

## M1 - Greybox: built, driving feel waits for the user's test (2026-12-17)
- Player: walk, sprint with stamina, jump, follow camera with zoom, keyboard, mouse and controller bindings
- Car: raycast vehicle with suspension, grip, handbrake slide, air control, chase camera
- Enter and exit with prompt, exit picks a free side
- Test level: roads, blocks, hill, stunt jump, speed bumps, crates, drift square
- F3 overlay, benchmark and screenshot options

Measured in the automated tests: 0-100 km/h in 5.8 s, top speed 156 km/h, 100-0 km/h in 34 m.
Measured with the release exe on a GTX 960 at 1080p without vsync: about 180 fps average, 142 fps slowest 1 percent.

Not tested: a physical controller, and mouse look in the running game.

## Next
Handling feedback from the user, then a plan for M2 (map pipeline v1).

## Known issues and limits
- The car passes the player without effect, being hit comes with the ragdoll work.
- Key bindings can be changed in code only, the settings screen comes in M7.
- Crouching, vaulting, swimming, ragdoll and animations are not built yet.
- GUT prints a wrong "GUT 0.0.0 is now available" line. Harmless.
