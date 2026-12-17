# Decisions

| # | Decision | Reason |
|---|---|---|
| 1 | Godot 4.8, pinned in `tools/setup_godot.ps1` | Latest stable. GUT 9.7.1 officially supports 4.7, our suite runs fine on 4.8. Fallback is 4.7.2. |
| 2 | Godot lives in `tools/godot/` in self-contained mode, outside git | Reproducible, no system install. |
| 3 | Custom raycast vehicle on `RigidBody3D`, not `VehicleBody3D` | Control over arcade handling and drift, reusable for bikes and tractors. |
| 4 | Generated chunks become binary `.scn`, not `.tscn` (deviates from SPEC 4.5) | Text meshes are too large and slow to load. Handmade scenes stay `.tscn`. |
| 5 | Python writes neutral data, a headless Godot script bakes it into chunks | Keeps the pipeline testable without Godot. |
| 6 | RD New with origin 52.1872 / 5.3762, +X east, -Z north, 256 m chunks | The area is about 4.8 x 4.1 km, so single precision is enough. |
| 7 | Autoloads appear in the milestone that needs them | No empty stubs. |
| 8 | GDScript warnings are errors in our own code | Godot does not reliably print warnings in headless runs. |
| 9 | Windows build is an `.exe` with a separate `.pck` | The world data will be large. Both files must stay together. |
| 10 | Dutch text through `.po` files with keys | English can be added as one extra file. |
| 11 | Game title is set once in `application/config/name` | The spec asks for one config value. The exe file name is separate. |
| 12 | Steering range shrinks with speed, with extra range only for counter steering | Stable at speed and slides stay catchable. |
| 13 | Entering a car is instant, without door animation | Allowed by SPEC 6.1 for the first version. |
