# Progress

## M0 - Setup: done (2026-12-17)
- Godot 4.8 project with Jolt, strict warnings, named physics layers, Dutch translations
- GUT and pytest suites, one command for all checks
- Windows export with automatic smoke test (`.ps1` and `.sh`)
- Map pipeline skeleton with tested RD New projection

## M1 - Greybox: done, approved by the user (2026-12-17)
- Player: walk, sprint with stamina, jump, follow camera with zoom, keyboard, mouse and controller bindings
- Car: raycast vehicle with suspension, grip, handbrake slide, air control, chase camera
- Enter and exit with prompt, exit picks a free side
- Test level: roads, blocks, hill, stunt jump, speed bumps, crates, drift square
- F3 overlay, benchmark and screenshot options

Measured in the automated tests: 0-100 km/h in 5.8 s, top speed 156 km/h, 100-0 km/h in 34 m.
Measured with the release exe on a GTX 960 at 1080p without vsync: about 180 fps average, 142 fps slowest 1 percent.

Not tested: a physical controller, and mouse look in the running game.

## M2 - Map pipeline: built, recognition waits for the user's test (2026-12-17)
- 340 chunks from OpenStreetMap and 3D BAG: all streets, about 33,700 buildings, water and green
- Minimap, street and district name on screen, teleport menu (F1) with 12 places

## M3 - World visuals: partly built (2026-12-17)
- Sidewalks, cycle paths, road markings, 1,380 street name posts, trees, lamps, street furniture, roofs and facades
- Streaming of chunks around the player
- Boone as the player character, with idle, walk, run, jump and landing

Measured with the release exe on a GTX 960 at 1080p while driving from all 12 places: 164 to 220 fps average, 133 to 185 fps slowest 1 percent.

## Next
Feedback from the user on the map, then finish M3.

## Known issues and limits
- The car passes the player without effect, being hit comes with the ragdoll work.
- Key bindings can be changed in code only, the settings screen comes in M7.
- Crouching, vaulting, swimming and ragdoll are not built yet.
- GUT prints a wrong "GUT 0.0.0 is now available" line. Harmless.
- Bridges, viaducts and tunnels are flat, at street level.
- Water can be walked through.
- Trees, houses and props have few variations. Traffic lights are always red, street lamps give no light.
- The minimap colors roads by surface, so asphalt side streets look like main roads.
- Other traffic, pedestrians and parked cars are not built yet (M4 and M5).
- `test_places.gd` failed once in three runs on the engine warning "Jolt Physics job system exceeded the maximum number of jobs". Cause unknown. Not seen in 12 runs of the exe.
