# Phase 2 – Story Travel and Chapter One Progression

## Implemented

- Added a reusable placeholder 1940s taxi built from low-poly meshes.
- Taxi interaction uses the existing interaction prompt and input system. The prompt appears when Arthur is nearby, after the opening office scene and after the case file has been opened.
- Taxi journey: brief pull-away animation, fade to black, destination transfer, fade back in.
- Added destinations in order: County Detention Office, Argent Hotel, Argent Hotel Service Corridor, County Courthouse.
- Added code-built detention-office and hotel-corridor story environments in the established muted Greyhaven palette. The existing hotel lobby and Sloane office sets are reused.
- Staged scenes 03 and 05 in their matching environments. After their cutscenes, the destination environment remains loaded and control returns to Arthur.
- Taxi progression advances after each destination scene. At the courthouse, scenes 06, 07 and 08 play in sequence.
- Story travel stage and case-file-examined state are stored alongside the existing seen-scene list in `user://story_progress.json`; existing progress files containing only `seen` remain compatible.
- Replaced the old story scene signal lambdas with bound callbacks and fixed toast replacement so an expired toast cannot call a freed label.

## Verification

- Godot 4.8 editor import: passed.
- Headless project startup: passed.
- Story tests: 14 passed, 0 failed.
- Non-story regression tests: 162 passed, 0 failed.
- End-to-end taxi route test: scene03 → scene04 → scene05 → scene06 → scene07 → scene08; passed.
- Taxi destination floor test: Arthur remains grounded on arrival.
- ZIP integrity: verified after packaging.

## Known limitations

- Taxi is a visual placeholder; there are no driving controls or vehicle physics.
- Destination environments are code-built story-set spaces. The detention office and hotel corridor are staged interiors, not complete explorable multi-room buildings with separate exterior door-entry gameplay.
- The taxi route uses fade transitions between destination spaces; it does not simulate continuous travel through the city.
- Physical Android visual/performance testing remains outstanding.
- Godot still reports shutdown ObjectDB/resource leaks in headless test processes. The tests themselves pass; the leaks are not claimed as fixed.
- `Running.fbx` and `sprinting.fbx` were received but not integrated into the player animation controller in this phase.
