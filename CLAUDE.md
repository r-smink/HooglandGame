# Hoogland City

Third-person open-world game (GTA style) set in Hoogland, Amersfoort, based on real map data.
Free roam comes first, missions are secondary. `SPEC.md` is the full specification.
Goal: a playable, stable, fun vertical slice that grows per milestone.
Windows build, target 60 fps at 1080p on a GTX 1660 class GPU.
"Works and feels good" beats "many half finished features".

**Current milestone: M3 (world visuals). Missions, farm, economy and homes are built early and wait for the user's feedback.** Status is in `docs/PROGRESS.md`.

## Tech stack
- Godot 4.8 (pinned, local in `tools/godot/`), GDScript, Jolt Physics, Forward+
- Python 3.11+ map pipeline in `tools/mapgen/` (own `.venv`)
- Tests: GUT 9.7.1 (`game/tests/`) and pytest (`tools/mapgen/tests/`)

## Commands (PowerShell, from the repo root)
- First time setup: `powershell -ExecutionPolicy Bypass -File tools\setup_godot.ps1`
- Generate the world (needed once after cloning): `powershell -ExecutionPolicy Bypass -File tools\build_world.ps1` (`-BakeOnly` skips the map pipeline)
- All checks: `powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1`
- Windows build: `powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1` (add `-DebugBuild` for debug tools)
- Installer: `powershell -ExecutionPolicy Bypass -File tools\build_installer.ps1` (`-Source <folder with the game>`)
- Run from source: `tools\godot\Godot_v4.8-stable_win64.exe --path game`
- Screenshot: append `-- --place=1 --screenshot=C:/path/shot.png`. More start options (`--home=`, `--mission=`, `--at=`) are in `game/core/launch_options.gd`
- Gameplay contract (missions, events, people): `docs/GAMEPLAY.md`

## Conventions
- Code, file names and comments in English. In-game text in Dutch through keys in `game/i18n/nl.po`.
- Never use em dashes or en dashes anywhere, only `-`.
- Static typing everywhere. GDScript warnings are errors in our own code.
- Numbers that affect gameplay live in `.tres` data resources, not in code.
- Systems talk through signals or the event bus, not through hard references.
- Add an autoload only in the milestone that uses it.
- World axes: +X east, -Z north, 1 unit is 1 meter, origin 52.1872 / 5.3762 (RD New).
- No real brands or persons. Log every asset and data source in `CREDITS.md`.

## Workflow
- Work per milestone. Finish all acceptance criteria before starting the next one.
- Commit after each finished part. Close a milestone with updated `docs/PROGRESS.md` and tag `m<number>`.
- Record assumptions and deviations from the spec in `docs/DECISIONS.md`.
