# Progress

## M0 - Setup: done (2026-12-17)
- Godot 4.8 project with Jolt, strict warnings, named physics layers, Dutch translations
- GUT and pytest suites, one command for all checks
- Windows export with automatic smoke test
- Map pipeline skeleton with tested RD New projection

Verified: all checks pass, the release exe runs headless and in a window with exit code 0.
`tools/build_windows.sh` has not been run yet.

## M1 - Greybox: next
Third-person player, one drivable car, enter/exit, test level, debug overlay.

## Known issues
- GUT prints a wrong "GUT 0.0.0 is now available" line. Harmless.
