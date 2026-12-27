# Phase 2 – Minimap Revision

## Changes
- Replaced the compact rectangular HUD panel and always-visible legend with a GTA-style circular minimap in the upper-left corner.
- The compact minimap shows the street grid, story-site markers, the player's position and facing direction, and the active destination highlight.
- Pressing **M** opens a larger city map. The location legend is arranged vertically on the **left** of the expanded map.
- Pressing **M** again or **Escape** closes the expanded map.
- Removed the old minimap offset so the full-screen map overlay can use the viewport dimensions.

## Verification
- Godot 4.8 editor import: passed.
- Headless project startup: passed.
- Focused minimap interaction check (M opens; Escape closes): passed.
- ZIP integrity: checked after packaging.

The street layout is currently a clean schematic grid with diagonal connectors; story-site pins use the actual site positions exposed by the city scene. Full visual verification on the target Android device is still required.
