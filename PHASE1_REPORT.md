# Phase 1 — Bug fixes and stability

## Changes made

- Added static physics collision to the city GLB's ground, road, and building mass meshes.
- Added collision for the building shell/detail meshes so the player cannot pass through building facades.
- Updated the third-person SpringArm to use a spherical collision probe, collision layer 1, and a larger wall margin. This allows the camera to pull forward before entering solid city geometry.
- Shortened the camera distance slightly and reduced the camera near clipping plane to reduce close-up clipping.
- Added automated checks for city collision coverage, stopping at a building face, and camera probe configuration.

## Verification

- Godot 4.8 editor import: passed.
- Main project GUI startup after the final collision changes: passed (exit code 0). The test environment has no ALSA audio device, so Godot fell back to its dummy audio driver; this is an environment limitation, not a project script error.
- Automated suite: 166 tests, 0 failed.
- The test suite still emits two expected malformed-save JSON parse errors from tests that deliberately load damaged save files.
- The test runner still reports one resource in use at shutdown; this is recorded as a cleanup warning, not hidden.

## Not yet verified

- Physical Android playtest.
- Visual camera movement around every building, tree canopy, and narrow alley.
- Full manual traversal of the city on touch controls.

## Next Phase 1 work

- Manually inspect camera clearance around trees and street props.
- Confirm collision does not block intended doorways, sidewalks, or story-site access.
- Investigate and remove the remaining test-runner shutdown resource warning.
