# Burden of Proof — merge report

## Source selection

- Main project: `bop-code-and-audio 3.zip` — selected as the newest complete project. Compared with `bop-code-and-audio2.zip`, it contains two later file revisions (`scripts/player/player.gd` and `tests/test_city.gd`).
- Character update: `burden of proof the new kind.zip` — used for its 143 new files under `assets/characters/` (models, textures, and Godot import sidecars).
- `bop-code-and-audio.zip` is an older, root-folder-wrapped version and was not used as the base.

## Merge policy

The newest complete project remains authoritative for scripts, scenes, story data, audio, tests, city systems, and player movement. The character update's 143 character asset files were added without replacing those project files. This avoids regressing features that already exist in the newer project, including:

- the credits screen and its data-driven credit list;
- the hotel lobby and Sloane's office story sets;
- the city texture and city-prop systems;
- the clerk courtroom camera shot;
- the newer player movement and curb handling.

The character role mappings in the main project already point to the added Drex, Gordon, Sloane, and officer models. The lawyer model and its animation resource are also included.

## Small integration fix

In `scripts/story/story_director.gd`, Elias is now added to the office scene tree before `ModelFigure.setup()` runs. The old order queried global transforms before the character was inside the scene tree. The new order removes those Godot transform errors during the office cutscene setup.

## Story and credits behaviour

Chapter One remains the only implemented chapter. The credits system is present and tested, but no Chapter One scene is marked as the end of the complete story, so credits are not forced to roll early.

## Known limitation

The officer rig visibly deforms when its arm/head pose is animated. The current courtroom keeps that officer static, so the defect is not exposed during normal courtroom staging. This is not silently presented as fixed.
