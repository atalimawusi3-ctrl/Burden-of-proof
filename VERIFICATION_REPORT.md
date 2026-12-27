# Verification report

Godot version used: 4.8.stable.official.6b1d9928d

## Checks completed

- ZIP integrity: all five supplied archives passed `zipfile.testzip()`.
- Source comparison: every file from the selected main archive is present in the corrected project; all 143 character-update-only asset files are present.
- Character assets: Drex, Gordon, lawyer, officer, and Sloane model assets and import sidecars are included.
- Godot editor import: completed with exit code 0.
- Main project headless startup (`--quit-after 120`): completed with exit code 0 and no script errors.
- Automated tests: the Godot test runner reported **163 tests, 0 failed**.
- Visual checks: street-level city renders and the opening city flyover rendered using Xvfb/Mesa. The officer pose capture also confirmed the known deformation when the officer is animated.
- Credits tests: all four credits tests passed, including the manager overlay test and model-credit coverage.
- Story tests: the office scene, hotel/Sloane story sets, subtitles, and Chapter One data checks passed.

## Test-runner shutdown note

After printing `163 tests, 0 failed`, the full-suite process reported two leaked ObjectDB instances and one resource still in use at shutdown, and did not exit within the external timeout. The individual completed suites and the full-suite result showed no failed assertions. The ordinary project startup exits cleanly. This cleanup warning is recorded rather than hidden.

## Not claimed as verified

- A full manual playthrough on a physical Android phone was not performed.
- The officer rig deformation is not fixed; the officer remains static in the courtroom.
- The full multi-shot cutscene capture helper did not finish in this environment, although the opening shot and street-level renders were captured.
