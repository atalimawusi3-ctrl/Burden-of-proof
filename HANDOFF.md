# Handoff: Burden of Proof (Godot 4.8), state on 2026-12-27

Base = user's Phase 2 zip (BurdenOfProof_Phase2_StoryProgression_01). Everything below the Phase 2 section was added on top of it; see CHANGED_FILES.txt in the patch zip.

Run tests: `./run_tests.sh` (headless; 183 tests, 0 failed at last run). Expected ERROR lines come from corrupt-save tests.

## Just built (this session)
- Law Book filled in (`data/cases/law_book.json`, 5 tabs, verified rows only; unknown penalties left out on purpose).
- New objections other_crimes, speculation, opinion (`data/cases/objections.json`) plus 4 clue templates using them.
- Story system for Chapter One ("The Last Witness"), voice script from the user's PDF:
  - `data/story/ch01.json`: 8 scenes, 159 lines, plus `clips` map (line id -> clip ids). Lines without an entry play as text only.
  - `scripts/story/story_data.gd`, `dialogue_runner.gd`, `story_director.gd`; `scripts/ui/dialogue_box.gd` (subtitles, choices, voice, Auto/Skip, `cinematic` mode).
  - Voice acting was removed (audio/voice deleted, clip map in ch01.json emptied). The dialogue box still plays clips if a line has any.
  - Case manager: `play_scene`, `play_story`, `play_opening_if_new` (plays scene01 then scene02 once, tracked in user://story_progress.json; skipped when headless). Director staged scenes: scene01 (city flyover), scene02 (law office with Elias + Arthur model), scene06/07 (3D courtroom). Other scenes fall back to subtitles on a dark card.
  - The old "Story" tab in the case book is switched off (ctx `scenes` is empty) because the user wants cutscenes in the world, like GTA.

## Not verified yet
- Cutscene shots were checked in software renders (opening flyover, office, Arthur and Elias shots look right; courthouse establishing shot shows a plain grey slab). Re-run `tools/capture_cutscene.gd` after any change (run it in the background with nohup, it takes about 2 minutes).
- Nothing tested on a real phone.

## Clip mapping problem (waiting on the user)
Clip counts differ from the script for Narrator (14 clips / 21 lines), Reed (9/13), Arthur (42/45), Hotel (6/7), Elias (15/14, mapped by hand with one split line). Only speakers whose clips match are linked: Elias, Whitmore, Mercer, Sloane, Judge, Finch, Second Voice, Officer, Arthur lines 1-25, Hotel lines 1-4. The user is resending a complete zip; when it arrives compare counts per speaker first and only link lines when order is certain. `/home/claude/work/*.py` held the helper scripts (script parsing, duration alignment); `build_story.py` regenerates `ch01.json` from the script PDF text.

## Decisions from the user
- Fixed protagonist Arthur Bell (no customisation). Fixed scripted main story with missions (map markers) plus sidequests (procedural cases, city errands); after the final chapter everything unlocks in the same city.
- Law office interior is code-built: do not touch `law_office.gd`.
- Audio and touch controls: the user handles them.
- Design doc must be updated (quiz-style interview first, per their preference).

## Next steps
1. Render and fix cutscene camera shots; make the opening feel like a game start (title card, fades).
2. Missions and map markers (also a minimap to the courthouse). DONE Dec 27: see "On-foot story missions" at the end.
3. Sets for the detention office, hotel lobby and corridor, and Unknown Man's office (scenes 03, 04, 05, 08).
4. Finish voice mapping from the user's full zip.
5. Update the design doc.


## Character models (added 2026-12-25)
- `scripts/world/character_library.gd`: role -> model file. Roles: reed (Thomas Reed, courtroom prosecutor; replaced Drex), whitaker (judge), mercer (hotel corridor scene), receptionist (Argent lobby scene), elias (Gordon, office cutscene), sloane (boss mafia, not placed in a scene yet), officer (police, replaces the courtroom bailiff). Missing files fall back to the code-built CourtFigure. `model_figure.gd` poses bones (arms down, nod, shake, gesture). Credits list is in the library (CREDITS), no credits screen yet.
- Tools: `tools/prep_model.gd` (decimate + shrink textures), `tools/rig_arms.gd` (gives a T-posed static model a 9-bone skeleton), `tools/capture_cast.gd`, `tools/capture_court_cast.gd`.
- Real gavel prop on the bench (`assets/props/gavel.glb`), taps on bang.
- KNOWN BUG: `officer_rigged.glb` stretches badly when the arm is raised or the head nods (neck and sleeve stretch); neutral pose is fine, and Sloane's rig works. Cause not found (bone rests and skin look the same as Sloane's). The bailiff is static so it is not visible in the game yet.
- The judge model (482k tris) cannot be slimmed with Godot's simplifier (mesh breaks into holes even at 57k); needs Blender. The code-built judge stays. The clerk upload is a headless clothing set (116k tris), unusable.
- Not placed yet: Sloane (scene 08 has no set), Mercer, Finch, receptionist, judge, clerk (all still code-built or unsourced).

## Story sets and credits (added 2026-12-26)
- `scripts/world/story_set.gd`: small built interiors (hotel_lobby for scene04, unknown_office for scene08), hidden until their scene plays; the director builds them on first use (`SET_FOR`, `SET_ORIGINS`) and `cases.enter_stage_set()/leave_stage_set()` hide and restore the street. Sloane (real model) stands in his office; the Second Voice is a code-built placeholder. The hotel receptionist is a code-built placeholder woman (CourtFigure "reporter"). Finch uses the courtroom clerk figure (new "clerk" courtroom shot).
- Credits: `scripts/ui/credits_screen.gd` + `data/story/credits.json` (edit this file to add names, voice actors, new model credits; a test fails if a model in the character library has no credit). `cases.play_credits()` rolls them; a chapter file can set `"credits_after": "<scene id>"` and the credits roll after that scene ends. No chapter sets it yet (only Chapter One exists). Drex (CC-BY-NC) is gone; Reed, Whitaker, Mercer and the receptionist were generated for the game with three.js, credited by a text line.
- Tools: `tools/capture_sets.gd`, `tools/capture_credits.gd`. Tests: 162 pass.

## City visual overhaul (Dec 26)
- `city_textures.gd`: procedural brick / asphalt / concrete, triplanar. Applied in `city.gd` (`_vary_building_colours`, `_texture_street`).
- `city_facades.gd`: muted period palette, framed recessed windows, stone cornices with brackets. Facade triangle cap raised to 70000 in test_city.
- `city_props.gd`: street furniture now uses the City Props pack (`assets/props/city/*.glb`, slimmed to 128 px textures). One MultiMesh per kind (`build_models`); mailbox, newsstand and barrel stay code-built. Manhole covers sit in the roads. Trees and bushes are sparse on pavements.
- Unused from the pack (not imported): street light, traffic lights, stop sign, bike rack, barrier, cone, leaves, floor trash, long bush/tree. The city model's own lamps are still used.
- TODO: credit the City Props pack author/licence in `data/story/credits.json` once known. Sidewalk texture, crosswalks, period cars, night look still to check.


## Phase 1 follow-up: storefront alignment and solid facades (Dec 26)
- Fixed generated storefront doors/windows floating away from the imported building fronts: facade offset reduced from 1.22 m to 0.36 m, matching the measured imported detail mesh projection.
- Added solid box collision to each building detail shell, closing walk-through gaps at storefront/window areas. Kept mass collision as triangle meshes so the larger mass footprint does not block pavements.
- Added regression checks for facade alignment and facade box collision.
- Full headless suite: 168 tests, 0 failed. Godot still reports 2 leaked ObjectDB instances and 1 resource in use at shutdown; this is tracked, not silently treated as clean.
- Physical Android playtest and visual confirmation of every storefront remain outstanding.

## Phase 2 story travel (Dec 26) — REPLACED on Dec 27 by on-foot story missions, see the section at the end
- Added `scripts/world/taxi_travel.gd`: reusable placeholder taxi, proximity interaction, short pull-away, fade transition and sequential destination travel.
- Taxi unlocks after scene02 and after the case file is opened from the office desk.
- Route: detention office (scene03), Argent Hotel lobby (scene04), hotel service corridor (scene05), courthouse (scenes06/07), then Sloane's office (scene08).
- Added code-built detention-office and hotel-corridor environments in `story_set.gd`; staged scenes03 and05 in `story_director.gd`.
- Destination set remains visible after the cutscene so control returns to Arthur at the destination. Taxi is ready for the next leg.
- `story_progress.json` now preserves `seen`, `travel_stage`, and `case_file_examined` fields while remaining compatible with older files.
- Reworked story scene callbacks to use bound methods; fixed toast tween replacement to avoid callbacks against freed toast labels.
- Verification: Godot import/startup passed; 14 story tests passed; 162 non-story tests passed; end-to-end taxi route scene03→scene08 passed.
- Limitations: taxi is not drivable; destination sets are staged spaces rather than full explorable buildings; Android playtest remains outstanding; existing shutdown resource leak warnings remain. Running/sprinting FBX files are not yet integrated.

## Pavements and crosswalks (Dec 26)
- `city_markings.gd`: concrete slab overlay on every block's pavement and zebra crosswalks on all four arms of each junction (two meshes, `PavementSlabs` and `Crosswalks`). Both use CULL_DISABLED because the shared quad winding faces down for horizontal quads.
- No fire escapes (the user did not want them).

## Taxi model (Dec 26)
- `assets/vehicles/taxi.glb`: the user's 1950s Checker taxi, slimmed with prep_model to 11k triangles, 256 px textures. `taxi_travel.gd` loads it, scales it to 5 m, flips it to face -Z and falls back to the old box taxi if the file is missing.
- Other vehicle uploads (1938 Vairogs flatbed, 1940 Ford V8, Volvo PV4) are not imported yet. The city's parked cars are baked into the city mesh.
- Credit the taxi model author in `data/story/credits.json` once the name and licence are known.

## Parked vehicles (Dec 26)
- `city_vehicles.gd`: the city model's 14 boxy parked cars are cut out of Street_detail/Street_glow (`_remove_old_cars`, positions in `OLD_CARS`) and replaced by the supplied models: 1940 Ford V8, Volvo PV4, 1938 flatbed and the Checker taxi (`assets/vehicles/`, slimmed). One MultiMesh per model, plus box collision (the old cars were not solid).
- Floating "VOLVO PV4" text mesh in the Volvo file is skipped by `CityProps.merged_mesh` (names starting with "Text").
- TODO credits for all four vehicle authors once names and licences are known.

## Movement (Dec 26): run, sprint, jump
- Mixamo clips in `assets/characters/lawyer/anims/` (running, sprinting, jumping). `PlayerModel` adds them as run/sprint/jump; gait follows speed (walk <= 3.2, run <= 5.4, else sprint). Player: Shift (or touch RUN button) runs at 4.6 m/s, sprint at 6.2 after 2 s of running; Space (or touch JUMP) hops 5 m/s up. Touch buttons are bottom-right in `touch_controls.gd`.

## QA report pass (Dec 26)
- HUD states: `hud_state.gd` fades minimap, clock, site name and touch buttons while `GameInput.locked` (dialogue, cutscenes, books, taxi); expanded map (M) stays. Compact minimap drawn at 68%.
- Courtroom: stronger lights plus two fills, `room_fill.gd` self-fill shader on the room, figures and story sets (0.32 courtroom, 0.45 story sets); gallery spectators seated at the bench.
- Dialogue cameras re-authored in `story_set.gd` (side/over-the-shoulder shots so Arthur no longer blocks the receptionist; Mercer close-up in the corridor; look targets lowered so faces sit above the dialogue panel). Opening city shot raised so no rooftop fills the foreground.
- `tools/audit_voice.py` writes `VOICE_AUDIT.md`: 57 of 159 lines unmapped; 42 of those have a clip with their own name on disk; 22 clips of 5+ words fail a length sanity check (e.g. a 19-word line in a 1.6 s clip), including mapped Elias lines. Mappings were NOT changed: listen first.
- Not done from the report: facial detail, hotel/office dressing, resolution tests, collision/objective/taxi test matrix (needs device play).


## On-foot story missions replace the taxi (Dec 27)
Decision by the user: the story is walked, not driven. The taxi is no longer installed in `main.gd` (`cases.taxi` stays null, so the prompt code is dormant). `scripts/world/taxi_travel.gd` is still in the repo, unused, in case taxi rides come back later.
- `scripts/story/story_missions.gd` (installed in `main.gd` as `StoryMissions`): Chapter One as four missions. The current one is derived from the scenes already seen, so there is no new save data (delete `story_progress.json` to restart the chapter). `STEPS` at the top of the file says where each mission is; change a `site` to move one.
  - Unlock: the opening is over (scene02 seen) AND the case file on the desk has been opened (`case_file_examined`). Until then the map line says "Read the case file on your desk".
  1. Hall of Records (stand-in for the detention office): scene03, on the detention office set
  2. Rooms to Let (stand-in for the Argent Hotel): scene04 (hotel lobby set), scene05 (corridor set)
  3. Courthouse: scenes 06 and 07 in the courtroom (cutscenes on arrival; NOT tied to the playable trial)
  4. Office, after the first real verdict (`case_finished`): scene08 on Sloane's office set
  Stepping into a mission's site starts its unseen scenes through `cases.play_story`. A scene that is already seen never replays.
- `minimap.gd`: new `objective_text` and `set_objective(site_id, text)`. The line shows under the compact map (and above NEXT: on the full map). The existing `target_site` highlight is what marks the place; before this, nothing in the game ever called `set_target_site`.
- `case_manager.gd`: new `can_play_story()` (no screen, fade, trial or chained story under way, including the 1.2 s gap between chained scenes).
- `story_director.gd`: the scene03/04/05 sets are hidden again after their scene (the "destination set stays visible" rule only existed for taxi free-roam). The player now stays on the street where they were standing.
- Tests: `test_missions.gd` added; the taxi test in `test_story.gd` became `test_the_story_is_walked_by_missions_not_a_taxi`; `test_the_hotel_and_sloanes_office_are_staged_sets` now expects the set hidden afterwards. Playtested in a software-rendered run: the whole chain scene03 to scene08 plays in order from a fresh save. Android playtest still outstanding.
- Missions are off in headless runs (like the opening).

## Driving: one owned car (Dec 28)
Decision by the user: this is not GTA, the lawyer follows the rules, so only ONE car is drivable: the lawyer's own 1940 Ford V8, parked at the kerb right outside the law office (`OWN_CAR` in `scripts/world/city_vehicles.gd`, the layout entry marked `"owned": true`). The other 14 parked cars are scenery and solid. `scripts/world/driving.gd` only offers "Drive: Your 1940 Ford V8" for owned cars. Driving, exit rules and handling constants are as built on Dec 27 (`drive_car.gd`, `driving.gd`); handling is untuned and untested on a phone. `tools/capture_own_car.gd` renders get in, drive and get out.

## Minimap rebuilt for accuracy; Drive prompt refresh (Dec 28)
- `scripts/ui/minimap.gd`: the compact map is now centred on the player and turns with the camera (what is ahead is up), 80 m view, real street grid (`ROADS`, same as `city_markings.gd`) at real width, a rotating N marker, and the current objective pinned to the rim when it is out of view. The old map drew the whole district squeezed into the circle, stretched it (244 x 284 m into a square), drew three invented diagonal roads and a road at z=140, and had the player arrow flipped north/south. The big map is north-up with north = +Z (so east is to the LEFT; it was a mirror image before), the same scale on both axes, centred. `project_heading_up()` is the tested core. `tools/capture_minimap.gd` renders both.
- `case_manager.gd` now re-checks the interact prompt every frame (`_process`), redrawing only when it changes. Before, the prompt was only refreshed on events, so "Drive: Your 1940 Ford V8" stayed on screen after walking away.

## Ambient traffic and night lamps (Dec 28)
- `scripts/world/traffic.gd` (installed in `main.gd` as `Traffic`, off in headless runs): up to `MAX_CARS` = 6 slow cars on the real street grid. Right-hand lanes (`LANE` 2.7 m), random straight/right/left choices at junctions that never leave the grid (smooth Bezier turns), they stop for the player standing in front of them and for each other (a 4 s deadlock release). Not drivable; the lawyer's own Ford stays the only one. Plain arithmetic movement, no wheel physics; `AnimatableBody3D` boxes (sync_to_physics OFF: the node must follow its position at once).
- Distance culling (the user's choice): a car further than `CULL_RADIUS` 70 m is not drawn and its box is off, but it keeps moving. Not built (not chosen): shared-mesh batching and auto-lowering density; one node per car (6 draw calls) is the current cost. Not yet measured on a tablet.
- Night lamps (glowing patches only, no real lights): traffic cars show head and tail lights after dusk (`set_night_amount`, called through the "night_lights" group from `city.gd`); every third parked car (not the owned Ford) gets dim red tail lights (`city_vehicles.gd: build_parked_lamps`).
- Tests: `tests/test_traffic.gd`. Render: `tools/capture_traffic.gd` (the traffic car is behind the player in frame 0; parked lamps not yet confirmed in a render).

## World layout and chunk culling (city expansion, steps 1-2)

- `scripts/world/world_layout.gd` is the single source for the street grid (`ROADS`, `ROAD_WIDTH`, `BLOCK_SPACING`, world bounds) and the chunk grid (`CELL=80`, `CELL_ORIGIN=-60`, `VIEW_RANGE=220`). City, markings, minimap and traffic all read it. When a district is added, change it here first.
- `scripts/world/world_chunks.gd` switches whole cells on and off by distance from the camera (falls back to the current 3D camera, so cutscenes work). It re-checks after 4 m of movement, polled every 0.2 s.
- Registered per cell: block meshes, courthouse meshes, facades (`Facades_<x>_<z>`), parked vehicles and props (one MultiMesh per kind and cell, meta `cell`). `ParkedVehicles` meta `slots` maps slot to [batch name, instance index].
- Draw calls rise slightly at today's size; the gain comes once the world grows.
- Tunable: fog clears at 330 m but cells drop at 220 m, so expect pop-in at the edge once the city is bigger. Pull `FOG_END_CLEAR` in or raise `VIEW_RANGE` then.
- Tests: `tests/test_chunks.gd`.

## City expansion: plan, status, next steps (written Dec 28 by the second Claude after Rudolf hit his limit)
This section is the missing handoff. The plan comes from the user's chat with Rudolf; the status comes from the repo.

**The plan (agreed with the user)**
- Three districts in total. The current one stays in the middle (law office, courthouse). New: **Harbor and Tenement** to the south (warehouses, docks, Harbor Import Co. on the water side; working-class apartments and corner shops inland; the sidequest/errand area) and **Uptown and Government** to the east (Argent Hotel, jail/detention office, Hall of Records, civic square; the real story places).
- New blocks are generated, plus a few hand-placed landmarks built from boxes ("the middle route": the structure and street-level detail are generated; the user may later supply small ornament models such as a statue, hotel sign, clock or lantern, which get placed on top). The courthouse stays as it is in `city.glb`; only the square around it is new. Water is a flat surface, not an animated harbor.
- Order of work, each step tested before the next: 1 one street-grid source (DONE), 2 chunk culling (DONE), 3 the building generator with a style per district (IN PROGRESS), 4 the Harbor and Tenement district, then Uptown and Government, each with its landmarks, 5 replace the mission stand-ins (Hall of Records = detention office, Rooms to Let = hotel) with the real detention office and Argent Hotel (change `site` in `story_missions.gd` STEPS and add the new site ids to `world_layout.gd`/`city.gd`).
- Known risk from Rudolf: the fog clears at 330 m but chunk cells drop at 220 m, so buildings may pop in at the edge once the city is bigger; pull the fog in or raise the cull range if so. Not checked on the tablet yet.

**Done**
- `world_layout.gd`: the one source for the street grid, bounds and chunk cells (steps 1 and 2, by Rudolf; chunk culling in `world_chunks.gd`).
- Step 3 so far: `building_generator.gd` (builds a building from tiers of boxes in a style: textured walls, trim, window rows, cornices, corner piers, ground-floor windows with awnings, a columned entrance with canopy, crown sign, blade sign, one box collider per tier), `generated_building.gd` (its root: lit windows dim by day and follow `set_night_amount` through the `night_lights` group), `landmark_specs.gd` (`argent_hotel(center, front)`), `tests/test_building_generator.gd` (7 tests), `tools/capture_hotel.gd` (stills to /tmp/hotel_*.png).
- The test hotel is 3 tiers, 37 m, about 8.7k triangles, 160 windows. It is NOT placed in the game yet. The capture tool puts it at (120, 0, 0), the first block east of the current district, facing the avenue at x=100.

**Things learned (save the next person an hour)**
- `ColorBatch.add_quad` panels are culled from the wrong side if built the "obvious" way. In `building_generator.gd` the right edge is `-t` (see `_fquad`). Boxes are unaffected.
- Stone/concrete texture plus a tint above about 1.0 blows out to white in this lighting. Walls use a tint around (0.86, 0.79, 0.67); the brick texture of the city model wants the opposite (about 1.22).
- Existing blocks: 28 m by 28 m footprints, 14 to 30 m tall, on a 40 m grid with 12 m roads; building faces sit at 10.5 m from a block's centre, leaving a 3.5 m sidewalk. The hotel (23 m base) is deliberately a bit taller (37 m) as a landmark.
- A generated building at night looks brighter than the dark city-model brick next to it; lower the style's `tint` if that bothers anyone.

**Next**
1. User judges the test hotel (render stills or run `tools/capture_hotel.gd`); adjust the style.
2. Second style ("harbor": warehouses, brick, loading doors; "tenement": fire-escape-free walk-ups, corner shops) and a block generator that fills a 28 m block with several buildings, plus sidewalks and ground for new blocks.
3. Extend `world_layout.gd` with the new districts (bounds, roads, sites, chunk cells), then update the things that still hard-code the old size: `LAMP_ROWS` and `ROAD_LAMP_ROWS` in `city.gd`, the city's outer walls, the scene 1 flyover camera path, the minimap range, traffic routes.
4. Place the hotel, detention office and the other landmarks; replace the mission stand-ins (step 5).

## South district (city expansion, step 4a: Harbor and Tenement)

- Built, tested and rendered; not yet checked on the tablet. Three new rows of blocks (z = -120, -160, -200) south of the old district: two rows of tenements, then the harbor, a quay (deck, railing, bollards) and flat water beyond. The world now runs z = -242 to 162.
- `WorldLayout` now has `ROADS_X` (north-south roads) and `ROADS_Z` (east-west roads, three new ones at -140, -180, -220), `BLOCK_SIZE`, `SOUTH_ROWS`, `QUAY_EDGE` and `south_blocks()`. The old single `ROADS` list is gone: the minimap, markings, lamps and traffic read the two lists. Traffic's `next_road(coord, direction, roads)` takes the list it crosses (`roads_crossed(f)`); cars now roam the south district too.
- `block_generator.gd` fills a block with generated buildings (pure-data `specs()` so tests can read them): tenement = four brick walk-ups (4-7 floors, street door, shop window with awning, roof clutter); harbor = brick warehouses with roller doors (two long ones or one big one). `building_generator.gd` gained the `tenement` and `harbor` styles, `entrance` ("hotel", "door", "loading", "none"), `lite` (cheaper windows and awnings), `rooftop` and a per-building `tint`.
- `south_district.gd` builds the ground, pavements, lane paint, quay, water, collision and the 15 blocks. Each block node carries the meta "cell" and is registered with the chunk culler by `city.gd`. Ground top is -0.1 (physics) and 0.0 (drawn), pavements 0.15, as in the old district. The asphalt tint is matched by eye to the old streets.
- Cost: a tenement block is about 4k triangles, a harbor block less; three draw calls per building (walls, detail, lit windows) while its chunk is drawn. If the tablet struggles, merge a block's buildings into shared meshes or lower `VIEW_RANGE`.
- Not done yet: the harbor and tenement landmarks, props and clutter specific to the harbor (crates, cranes, boats), the minimap's big-map layout for the taller world, the intro flyover path, story sites in the south, and the Uptown and Government district.
- Tests: `tests/test_south_district.gd`. Stills: `tools/capture_south.gd` (/tmp/south_*.png).

## ColorBatch boxes are inside-out by default (found on the tablet, Dec 29)

- The user saw the new tenements as frames with "no walls". Cause: `ColorBatch.add_box` winds its faces so a box shows its INSIDE (Godot draws clockwise faces; the box is counter-clockwise from outside). That suits rooms you stand in (law office, court), but a solid building seen from the street lost its near walls and showed the inner faces of the far walls. Desktop stills hid it because the two look alike from far away.
- Fix: `ColorBatch.outward_boxes` (default false, so the rooms are untouched). `building_generator.gd` and `south_district.gd` set it on every batch. This also corrects the Argent Hotel test building.
- Still inside-out (same cause, smaller effect, not changed): boxes in props, parked vehicles, shopfront facades and the original district's extras. If any look hollow up close, set `outward_boxes = true` on that batch and check it from outside.
- The quay railing now has its own solid collision box (it used to be only drawn; the player stopped at the world edge wall past it).
- Tests: winding (`_faces_outward`) and railing tests in `tests/test_south_district.gd`. Stills: `tools/capture_south_corners.gd`.

## East district (city expansion, step 4b: Uptown and Government)

- Built, tested, rendered; not yet checked on the tablet. The world now runs x = -122 to 242, z = -242 to 162.
- `WorldLayout`: `ROADS_X` gained 140, 180, 220; `BOUNDS_MAX.x` = 242; `EAST_COLUMNS` (120, 160, 200), `EAST_ROWS` (z -200 to 80), `LANDMARKS` (block centre to landmark key), `PLAZA`, `east_blocks()` and `new_blocks()` (south + east = 39 blocks; the old district's blocks still come from the city model). The three southern east rows carry on the tenements and harbor; z = -80..40 are uptown; z = 80 is civic.
- Styles: `uptown` (pale stone: one 21 m building with a set-back upper block, or four towers of 6-10 floors) and `civic` (one wide 3-4 storey block with a columned entrance), generated by `block_generator.gd`. New generator style `civic`; spec key `ground_windows` (false = plain ground floor on the sides).
- Landmarks (`landmark_specs.gd`, built full-detail, placed by `block_generator.specs`): Argent Hotel at block (120, 0) facing the avenue (west); Detention Office at (160, -80) facing north, lettered DETENTION; Hall of Records at (120, 80) facing west. Civic square at (160, 0): fountain, four benches, eight trees, all solid, plus an empty `OrnamentSlot_Fountain` marker for a statue or model the user supplies later (built in `south_district.gd::_civic_square`).
- The plaza north of the last east road (z 106-162, x 122-242) is plain paving, no furniture yet. The world edge there shows open sky beyond it.
- `south_district.gd` now builds everything new (the name stayed): ground for the south strip and the east block, pavements, plaza, paint for the new roads, quay, water, collision, all block nodes. Props, lamps, traffic, minimap, markings and chunk culling follow the layout automatically.
- Not done (step 5): the missions still point at the old stand-ins (Hall of Records and Rooms to Let in the old district). Next: change `site` in `story_missions.gd` STEPS to the new places (detention office at about (160, -66), Argent Hotel entrance at about (108, 0), hall of records at about (108, 80)), add them to the minimap markers and the mission-site logic, and update the mission text.
- Tests: `tests/test_east_district.gd`. Stills: `tools/capture_east.gd` (/tmp/east_*.png).

## Missions point at the real places (city expansion, step 5)

- `WorldLayout.NEW_SITES` holds story sites that are not in the city model: `Detention` (160, 0.15, -67.5) at the Detention Office's north entrance and `ArgentHotel` (107.5, 0.15, 0) at the Argent Hotel's west entrance. `city.gd` adds them to `sites` with a trigger (radius 4 m) like the model's own, and gives them display names. The minimap legend lists both (10 sites now).
- `story_missions.gd`: the "client" mission goes to `Detention` ("Meet your client at the County Detention Office") and the "hotel" mission to `ArgentHotel` ("Investigate the Argent Hotel"). The scenes still play on their own sets, as before.
- The old stand-in sites `Records` and `WitnessHome` are still in the model and on the map, with no mission. `Records` is now displayed as "City Clerk's Annex" (plan: errand sidequests such as pulling a file); `WitnessHome` stays "Rooms to Let" (plan: witness-interview sidequests). The id `Records` did not change. The east district also has a real Hall of Records building but no site for it yet. Still open: whether the east district's real Hall of Records gets a site (plan: bigger records-research missions later).
- The roads of the east district are drawn on the minimap up to the top edge, past z = 100 where only the plaza lies. Cosmetic.
- Tests: `test_missions.gd`, `test_city.gd` (site list), `test_minimap.gd`, and the site tests at the end of `tests/test_east_district.gd`.

## Placed props (added 2026-12-30)
- The user generated these with three.js, so there is no author or licence to credit; `data/story/credits.json` has one line saying so. Files: `assets/props/east/` (marquee, statue, entrance lanterns, records clock, and `east_district_bundle.glb`, which holds four props: Park_Bench, Stepped_Planter, Newspaper_Stand, Telephone_Booth) and `assets/props/harbor/` (crane, fishing boat, rowboat, lifebuoy, rope coil, barrel, stacked barrels, crate, stacked crates, pallet). The crane is the dedicated `dock_crane_hero` upload (1716 triangles); the smaller 628-triangle crane in the quay zip is not used.
- `scripts/world/placed_props.gd`: `placements()` is the pure-data list (model, position, yaw, scale), `build()` makes one group per chunk cell (meta "cell", adopted by the chunk culler in `city.gd`) with a StaticBody3D for the solid parts (`SOLIDS`, boxes in the model's own frame). Scenes are instanced, not merged, so the imported LODs stay. Embedded OmniLights are stripped. Every model faces +Z (yaw 0); yaw -PI/2 faces -x, PI faces -z.
- Placed: marquee on the Argent Hotel front wall beside the door; clock above the Hall of Records door with a lantern pair at its steps; a lantern pair at the Detention Office steps; the statue on the civic fountain (its `OrnamentSlot_Fountain` marker is still there, the statue is placed by position); two benches, two planters, a newsstand and a phone booth in the plaza; two cranes, three boats (past the quay edge, in the water), cargo clusters, four lifebuoys on railing posts and three rope coils at bollards on the quay.
- Per-cell triangle budget is 60000 (a test checks it). Heaviest: statue 9.8k, stacked barrels 8.3k, bench and planter about 5.5k each.
- Tools: `tools/view_props.gd` renders a contact sheet of every model (/tmp/props_sheet.png); `tools/capture_props.gd` takes in-game stills (/tmp/props_*.png). Note the capture window is 1280x720 whatever `root.size` says.
- Not done: the plaza is still sparse; the hotel entrance lanterns were left out (the pavement there is only 2.5 m); the lantern models glow by emissive material only, not by real lights, and are not in the `night_lights` group; the crane's grey-blue colour is close to the sky colour at distance.

## Rooms to Let (home) and records research

- **Home room**: `scripts/world/home_room.gd`, built at `HOME_ORIGIN (-400,0,400)`. Hotspots: door, bed (rest until 07:00 + save to slot1-3), wardrobe (wear or buy suits). Enter from the `WitnessHome` site. Exit spawns at the site position, yaw 0 (untested on foot).
- **Outfits**: `scripts/cases/outfits.gd` (charcoal $0, brown tweed $40, grey flannel $40, blue serge $60). Caveat: the tint multiplies the whole body albedo, so skin is tinted too. Needs a proper suit material later.
- **Records research**: `data/sidequests/records.json` + `records_jobs.gd` + `records_screen.gd`. City Clerk's Annex (8:30-17:00, 15 min/pick, $15-20) and the new Hall of Records site (9:00-16:00, 40 min/pick, $70-90, 3 steps). Wrong picks cut pay by 25% each (min 25%); reputation only for a clean run.
- **New site** `HallRecords` at (106.5, 0.15, 80); minimap legend now has 11 rows.
- **Saves**: optional `records_done`, `outfit`, `outfits_owned`, validated in `save_game.gd`.
- Tests: `tests/test_records.gd`, `tests/test_home.gd`. Stills: `tools/capture_home.gd`.

## City errands

- `data/sidequests/errands.json` (8 jobs) + `scripts/cases/errands.gd` + `scripts/ui/errand_screen.gd`. Pick up at one of the Diner, Pawn and Loan, Detention Office or Argent Hotel, walk it to another, get paid ($10-15, some +1 reputation). Text only, one errand carried at a time, both ends keep opening hours (Diner and Hotel 24 h).
- Case manager: `errand`, `errands_done`, `_errand_prompt()`, `open_errand()`, `errand_summary()`. Saved as `errand` and `errands_done`; an unknown errand id in a save is dropped.
- Known gap: the carried errand only shows in the pickup toast; no HUD line or minimap marker yet (`errand_summary()` is ready for one).
- Tests: `tests/test_errands.gd`. The old "diner has no case features" test now uses the crime scene.

## Rigged cast: Whitaker, Reed, Mercer, receptionist

- Models in `assets/characters/{whitaker,reed,mercer,receptionist}/`, slimmed with `tools/prep_model.gd` (now also merges each rig into one mesh with a surface per material): 6-11k triangles each, one node. Originals are the uploads (not in the repo).
- `model_figure.gd` plays the model's own clips (Idle always; Nod, Head_turn, Speak, Greet when present). Models without a clip for a reaction get the old code-posed nod/shake/gesture/bang, which takes the bones over for a moment and then returns to Idle. Rigs with short bone names (`upperArmR`) and Mixamo names are both handled.
- A seated figure (the judge) is lowered 0.42 m to chair height; the bench hides the legs.
- Unused clips: `Walk`, `Read_documents` (judge), `Offer_keys` (receptionist). Whitaker's `Speak` is used for gestures.
- Stills: `tools/capture_new_cast.gd`, `tools/capture_sets.gd`, `tools/capture_courtroom.gd`.

## Errand marker

- `case_manager.errand_changed(site, text)` fires on taking or delivering an errand and after loading a save; `main.gd` connects it to `minimap.set_errand`. The minimap draws a white ring on the destination (on the rim when it is off the compact map), the errand line under the mission line, and "ERRAND: ..." on the full map. Still: `tools/capture_errand.gd`.

## Map routes

- `scripts/world/route_planner.gd`: street-grid route (Dijkstra over the 9x9 intersections) from a point to a point; streets only, buildings ignored. `minimap.route_to(site)` plus `_draw_route`: white line to the errand destination, yellow line to the story objective (drawn on top), on both the compact and the full map. No route while the player is inside an interior. Tests: `tests/test_route_planner.gd`.
- Where both routes share a street the yellow one hides the white one. Not done: waypoints set by tapping the map, and a 3D arrow in the world view.

## Sky clouds

- `assets/shaders/sky_clouds.gdshader` replaces the ProceduralSkyMaterial: gradient sky, one 256 px seamless noise texture (made at start in `atmosphere._make_noise`) projected as a drifting cloud layer, a second read toward the sun for lit edges and shadowed middles, and a sun/moon disc. At most 4 texture reads per sky pixel.
- `atmosphere._apply` feeds it the clock's colours, sun direction, and cloud cover (`CLEAR_COVERAGE` 0.18 on clear days up to 1.0 in rain; wind speeds up in rain; sun disc hidden in rain). `fog_sky_affect = 0` so fog no longer flattens the sky to one colour.
- Not volumetric in the true sense (a flat layer, no parallax); it looks thick through the two-read shading. Stills: `tools/capture_sky.gd`. Tests: `tests/test_sky.gd`. Not yet tried on a phone GPU.

## Case work: guilty clients, questioning, scene spots

- **Generator** (`case_generator.gd`): ~1 case in 4 has a guilty client (`client_guilty`, culprit = client, `state_weak` half the time); ~40% of innocent clients hide something (`client_lies`); `trial_days` 3-5; scenes are real Greyhaven places (`scene.site` is a city site id: SyndicateFront, CrimeScene, PawnShop, Diner, ArgentHotel). Each scene has 4+ `spots`. Each witness and the client have `tone_best`/`tone_worst`/`demeanour`. Data: `data/cases/crimes.json`, `interviews.json`. Existing seeds now give different cases (old saves get the "case file was updated" note).
- **Questioning** (`interview.gd`, `interview_screen.gd`): push/press/gentle. Best tone changes the story (adds the next exhibit, or the client confesses / admits the lie); worst tone clams them up until the next day; the third gets nothing. Opened from the case book (Case tab: client, Witnesses tab: witnesses).
- **Scene spots** (`scene_search_screen.gd`, `case_manager.open_scene_search`): stand at the real place and interact ("Search the scene"); some spots cost an hour (`WorldClock.pass_hours`). The old one-click investigator is gone from the book (`collect_all_evidence` remains for tests).
- **Trial date**: `WorldClock.day` counts days (saved). Late trials start with a lower jury (6/day, cap 18); an uncaught client lie costs 10. No hard fail.
- **Guilty client** (`guilty_options_screen.gd`, `resolve_guilty`): guilt is known after a confession or 2+ state key clues. Plead down (+3 rep, +$70, +1 integrity), withdraw (-3 rep, +1 integrity), defend the facts (trial `mode: facts`, wins only against a weak state case) or tricks (`mode: tricks`, +$250 but 35% to be exposed, -2 integrity). `integrity` is saved and is the counter for the endings. Ledger results can now be won/lost/plea/withdrawn.
- Validator checks scene spots, tones, guilty-case winnability. Tests: `tests/test_case_work.gd`. Capture: `tools/capture_casework.gd`.
- Not verified on device: walking up to a scene site and the prompt; the interview and spot screens on a phone.

## 1940s courthouse (exterior and trial room)

- `assets/city/courthouse_1940s.glb` (uploaded model, three.js-generated like the other props): `city.gd` replaces the old block courthouse with it (exterior, lawn squeezed to fit; entrance faces the road; intro flyover updated). Patch came from the user's `courthouse_update.zip`.
- `courtroom.gd` no longer builds the room from boxes: it loads the same file, drops the `lobby` and `chambers` groups, and mirrors/shifts the rest (`ROOM_OFFSET`, scale x -1) so the old staging layout still holds (bench north, jury east, entry south). New people positions, gallery benches, lights and six camera shots were retuned to this room. The Reporter figure is gone (the model has one clerk desk). The outer shell stays because it holds the north/east walls and the ceiling.
- Not checked: the room on a phone (about 13k triangles for the room, plus figures), and the exterior seen from the street on a phone.

## Chapter One as a playable case
- `data/story/ch01_case.json` is a hand-written case in the generator format (Whitmore, Reed, 2 scenes with spots, 3 witnesses, 6 clues). Reserved seed `1947001` (`CaseGenerator.STORY_CASES`), so saves rebuild it like any other case. `Validator.validate` passes it.
- **Draft text (not from the script, rewrite freely):** witness names Nora Quill and Gus Halloran, Leonard Pike (herring), Whitmore's hidden secret (grey-suit man near Room 214), all clue texts, spot labels and spot flavour lines. Mercer's and the receptionist's statements reuse the script's facts.
- `story_missions.gd` steps: client (scene03) → case filed → hotel (scene04, grants clue c1) → search 2 spots at the hotel → Mercer (scene05) → search 1 spot at Caldwell's building → courthouse cutscenes (06, 07) → real trial (step `defend`, ends when the case is in the ledger) → scene08 at the office.
- Not done: the scene04 choice does not map to interview tones; the interview replies have no voice clips; trial cross-examination does not exist.

## Staged acting (scene 2 first)
- Mixamo clips in `assets/characters/lawyer/anims/`: Standard_Walk, Stand_To_Sit, Sitting_Idle_1, Sitting_Talking, Sit_To_Stand, Cocky_Head_Turn.
- `scripts/story/stage_clips.gd` retargets them by plain bone name onto any Mixamo rig (Arthur: `mixamorig7_Hips`, Elias: `mixamorig_Hips_01`). Walk and seated loops are in place; sit/stand keep the hips travel (`offsets`).
- `scripts/story/stage_actor.gd`: `walk`, `walk_then_sit`, `stand_then_walk`, `turn`, `talking`, `snap` (an interrupted action jumps to its end, so tapping through dialogue never leaves someone half-way). `StageActor.attach(figure)` works for a ModelFigure or the PlayerModel.
- `ModelFigure.enable_stage_clips()` switches off the code-made nods/gestures for that figure.
- Scene 2 blocking is in `story_director._stage_office` (keyed by line id); positions are the `OFFICE_*`, `ELIAS_STAND`, `ARTHUR_STAND` constants. Cameras follow the actors.
- `law_office.gd`: desk chair now faces the desk and sits at z -2.45; the client chair is square in front of the desk at z -0.1 (the second client chair is unchanged).
- Render checks: `tools/capture_office_layout.gd` (top/door view of the seats) and `tools/capture_stage.gd` (plays scene 2 and saves /tmp/st_*.png).
- Not done: no standing idle clip for Elias (he holds a still pose), no "slide the file" clip, other scenes are not choreographed yet.

## Scene 3 (detention office) staged, Whitmore model
- `assets/characters/whitmore/whitmore.glb` (user's model, 22 bones, its own Idle/Look_down/Nod/Speak/Walk clips) is the `whitmore` role in `character_library.gd`. Credited as generated with three.js.
- `stage_clips.gd` now retargets two ways: rigs close to Mixamo's (Arthur, Elias) copy the rotations; rigs posed or built differently (Whitmore: identity bone frames and an A-pose) go through `_retarget_global` (model-space swing plus a rest alignment step). The switch is `MAX_SIMPLE_DELTA`.
- The officer rig has only 9 bones and turned upside down with the clips, so the officer is not given stage clips: he is placed and slid (`_slide`). A full-skeleton officer model would let him walk and stand properly.
- Set: `story_set.gd` detention office has the steel door in the east wall (the old free-standing slab is gone), an interview table and two chairs. Whitmore sits north of the table, Arthur south.
- Blocking: `story_director._stage_detention`: Arthur walks in (WHIT_001) and sits (ARTHUR_011); the officer appears at OFFICER_001; both stand (WHIT_019, ARTHUR_025); Whitmore is led out at WHIT_020. Cameras follow the actors (`_detention_shot`).
- `tools/capture_scene3.gd` renders the scene at each beat to /tmp/s3_*.png.

## Scenes 4 and 5 staged
- Scene 5 (corridor): Mercer walks down the corridor toward Arthur in steps, stops close, and on "Go home" turns with your `Turn_Briefcase.fbx` clip (registered as `turn_away`) and walks off. Cameras follow the actors. Mercer's 19-bone rig maps onto Mixamo names through `StageClips.ALIASES`.
- Scene 4 (lobby): Arthur walks in to the desk; the receptionist uses her own Greet/Offer_keys clips. No guests yet: they come later as the user's own models, so none are placeholder-built.
- Note: the turn clip is a briefcase turn, so Mercer's arm may hold a carrying pose for the turn (no prop).

## Camera pacing and the Caldwell site
- Scene 3 (detention office) holds one camera angle for the whole scene (the Whitmore-side shot, following Whitmore); it never cuts to a speaker.
- Every other staged scene glides to the new shot over `GLIDE_SECONDS` (1.2 s) instead of snapping, and the dialogue box waits `speaker_lead` (1.1 s) when the speaker changes, so the camera is already turning before the words show. Tapping during the wait shows the line at once. The first shot of a scene is still a plain cut. Courtroom cuts glide for the same time.
- The Caldwell building search site was at the centre of a 28 m building block, so nobody could reach it. `City.SITE_MOVES` puts it at (-40, 0, -13), the street face, like the other sites.

## Argent Hotel lobby is now the user's model
- `assets/story/argent_hotel_lobby.glb` (about 52k triangles, 6 omni lights, 5 textures, 24 x 20 x 8 m; door on the south side, reception desk on the north wall) replaces the code-built lobby. `StorySet._build_lobby_model()` loads it with shadows off; the old box-built lobby stays only as a fallback if the file is missing.
- Marks: receptionist behind the desk at (0, 0, -8.6), Arthur at the desk (0, 0, -5.0); he starts at the door (0, 0, 7.0) and walks the length of the lobby on the first narration line. Shots: clerk (front-left, Arthur out of frame), Arthur (from behind the desk), wide (from the south-east, follows Arthur).
- No guests yet: the user will add their own models later.
- `tools/capture_lobby_model.gd` and `tools/capture_lobby.gd` render the model alone and scene 4 in the real world.

## Scene 8 (Sloane's office) staged
- Sloane stands at the window with his back to the room (his 9-bone model has no clips, so he is moved by tween). On "Yes?" (`CH01_SLOANE_007`) he turns, steps to the desk, and the telephone handset prop lifts to his ear; on `CH01_SLOANE_010` ("He hangs up") it goes back. The handset is a code-made draft prop (`StorySet.handset`), replaceable.
- The second man (placeholder figure) stands by a new west-wall door, in shadow (a dark see-through layer over his meshes, `_in_shadow`). The leather chair moved left to clear the window.
- One slow 60 s push-in camera for the whole scene, no cuts between speakers.
- Bug fixed: Sloane's office was built at the same origin as the player's home (-400, 0, 400), so the home's bed and wardrobe showed up in the scene. It is now at (-400, 0, 2000).

## Sloane's office is now the user's model
- `assets/story/sloane_office.glb` (about 28k triangles, 5 omni lights, 4 textures, about 20 x 18 x 6 m; the desk faces the seating area, the big window is in the north wall behind it) replaces the code-built office. The box-built office stays only as a fallback if the file is missing (`StorySet._build_office_model`).
- The telephone in the model is used as it is: its handset mesh (`Mesh51`) is given a pivot of its own and lifted to Sloane's ear by the director, then put back. The old code-made handset prop only exists in the fallback office.
- Marks: Sloane at the window (1.7, 0, -5.0) with his back to the room; at the phone (1.5, 0, -3.1) behind the desk; the second man stands in front of the desk in shadow (-0.2, 0, 0.7). The near wing chair hides him at the start of the push-in; he shows as the camera comes closer. Move his mark in `StorySet.mark` if that should change.
- Camera: one 60 s push-in, from the south-east corner (high, over the armchair) toward the desk and window.
- `tools/capture_model_top.gd` renders any model from above and four sides (for placing marks).

## New Elias Vale model
- `assets/characters/elias/elias_vale.glb` (22 bones, own clips Idle-loop/Speak-loop/Nod/Look_down/Walk-loop, generated with three.js) replaces the old Gordon model, whose folder and CC BY credit were removed; the credits line now reads "Elias Vale: generated for the game with three.js". Role `elias` in `CharacterLibrary` points at it.
- Scene 2 was re-rendered with it: the walk, sit, stand and turn clips retarget through the global path like Whitmore's.

## Standing idle clip
- `Standing_Idle.fbx` (from the user) is now the `stage/stand_idle` clip: a looping, in-place breathing idle used by every stage-clip figure that stands still (Elias, Whitmore, Arthur when he has no idle of his own). The old first-frame pose of the head turn is kept only as a fallback if the file is missing.
