# Architecture

## Layers
1. **Map pipeline** (`tools/mapgen/`, Python): downloads and cleans open geodata, writes geometry, road graph and minimap.
2. **Bake step** (headless Godot script, from M2): turns that output into chunk scenes with meshes, colliders and LOD.
3. **Game** (`game/`, Godot): streams chunks and runs gameplay.

## Game folders
| Folder | Content |
|---|---|
| `core/` | Entry scene, launch options, automated runs, autoloads `EventBus` and `InputSettings` |
| `player/` | Player, stamina, follow camera, `data/*.tres` |
| `vehicles/` | `RaycastVehicle`, `RaycastWheel`, `VehicleData`, `data/*.tres` |
| `interaction/` | `Interactable` zone for prompts |
| `ui/` | HUD and debug overlay |
| `levels/` | Greybox test level |
| `i18n/` | Translations |
| `tests/` | GUT tests, not exported |
| `addons/gut/` | Test framework, not exported |

Other folders follow SPEC section 19 and appear when they get content.

## Vehicles
A driver, player or AI, only sets `throttle`, `brake`, `steer` and `handbrake` on a `RaycastVehicle`.
All handling values come from its `VehicleData`.

## Physics layers
1 world, 2 player, 3 vehicles, 4 characters, 5 props, 6 interaction, 7 water

## Automated runs
Arguments after `--` are read by `core/launch_options.gd`: `--smoke-test`, `--screenshot=<path>`, `--benchmark` and `--drive`.

## Risks
| Risk | Approach |
|---|---|
| Map pipeline (dirty OSM data, junctions, roundabouts) | Flat strips in M2, junctions in M3. Cached raw data, every step tested separately. |
| Traffic AI (deadlocks, roundabouts, priority) | Validate the lane graph in M2. Build AI on a test level with one junction and one roundabout first. |
| Vehicle feel | Solve in M1, everything tunable in `.tres`. |
| Performance | Debug overlay from M1, MultiMesh and LOD in M3. Development PC has a GTX 960, below the target GPU. |
| Overpass overloaded | One query for the area, backoff, mirror, Geofabrik extract as last fallback. |
