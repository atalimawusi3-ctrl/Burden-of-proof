# Cases, the law office and the books (Phase 1 steps 6-9, reworked)

## How it plays
1. Walk to the **Law Office** door on the street. The hint says "Tap or press E: enter the law office". The screen fades, and you are inside.
2. Inside you can walk around a real room: desk, bookcase, filing cabinets, window, coat rack, rug, chairs.
   - **Desk**: tap or press E to pick up the **Case Book** (it leaves the desk while you read it).
   - **Bookcase**: tap or press E to take down the **Law Book** (it leaves the shelf while you read it).
   - **Door**: tap or press E to leave. You step out onto the street.
3. **Case Book**, with ribbon tabs down the edge:
   - Docket: reputation and money, take a **random case** or type a **seed**; ledger of closed cases on the next page.
   - Case, Evidence, Witnesses: only when a case is open. Exhibits show where they came from, the skill involved and the weak point.
   - Save: autosave and three manual slots.
4. Walk to the **County Courthouse** and tap or press E to argue the open case (the courtroom screen is unchanged from before).
- Turn pages with the Previous/Next buttons or the left/right arrow keys. Tabs jump to a section. Close book, or Esc, puts it back.
- While a book is open the player stands still (GameInput.locked). Rain stops and the lighting changes while you are indoors.

## Where things are
| Path | What |
| --- | --- |
| scripts/world/law_office.gd | The interior, built in code from simple shapes (no assets). 4 lights, no shadows, filler books in one MultiMesh. Hotspots: door, desk, shelf. Placed at (400, 0, 400) by main.gd, far from the street. |
| scripts/world/atmosphere.gd | New `set_interior(bool)`: no moon, no fog, warm dim ambient indoors. |
| scripts/cases/case_manager.gd | Added to main.gd as "Cases". Entering/leaving the office (with a fade), hotspots, both books, courthouse, saving, ledger. |
| scripts/ui/book_kit.gd, book_view.gd | The look (paper, ink, leather, brass) and the two-page book with tabs and page turning. Pages are built only when shown. |
| scripts/ui/case_book_screen.gd, law_book_screen.gd | The two books. |
| scripts/cases/ (generator, validator, courtroom_state, save_game, game_data) | Unchanged logic from before; save_game now also stores the ledger. |
| data/cases/*.json | Crimes, clue templates, objections, prosecutors, names, **law_book.json**. |
| scripts/input/game_input.gd | `locked` flag (ignore move/look/interact while a book is open). |
| tests/ | test_law_office, test_books, test_case_manager, test_saves, test_cases_logic, test_input_lock, fake_city. |

## The law book is empty on purpose
Entries in data/cases/law_book.json have `"text": ""`, so each page says it has not been written yet. Fill in `text` once the 1940s New York rules have been checked. A test makes sure every objection in the game has an entry.

## Saving
- Autosave when the case changes (case taken, evidence collected, dropped, verdict) and when the app is backgrounded or closed. The game continues from the autosave at start.
- A save holds reputation, money, the ledger, the active case (seed + evidence collected) and the player's position and facing, including being inside the office. A trial in progress is not saved.
- Files: `user://saves/<slot>.json`, written to a temp file then renamed. Damaged files are refused with a message. A fingerprint of the case warns if you edited the data files after saving.
- To wipe progress while developing: delete the files in `user://saves/` (Godot: Project menu -> Open User Data Folder).

## Known limits
- I could not see your city model's buildings. There is no physical door on the building: entering uses the Office site trigger plus the fade. Leaving puts you at the Office site + `OFFICE_EXIT_OFFSET` (0, 0.5, -2.6) in main.gd, facing away from the building. If that is the wrong side of the door, change that one vector.
- The courtroom screen still uses the old dark text panel; it is the next candidate for the book treatment.
- Evidence collection is the "Send the investigator" shortcut (all at once). Searching scenes and questioning witnesses are not built.
- The client is always innocent. Reputation and money are placeholder numbers.
- Objection wording in objections.json is generic placeholder text, not verified law.
- Checked here only with a software renderer and Godot 4.4.1 and a stand-in for the city. Frame rate on your low-end device and the real city are untested.
