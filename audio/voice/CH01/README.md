# Burden of Proof — Chapter 1 Voice Clips

Individual dialogue lines extracted from `Burden_of_Proof_Chapter1_Voice_Acting.mp3`.

## Naming convention
`CH01_<CHAR>_<NNN>.mp3`

| Code | Character |
|------|-----------|
| NARR | Narrator |
| ELIAS | Elias Vale |
| ARTHUR | Arthur Bell (player) |
| WHIT | Samuel Whitmore |
| MERCER | Detective Frank Mercer |
| REED | Thomas Reed (ADA) |
| JUDGE | Judge Harold Whitaker |
| FINCH | Walter Finch (court clerk) |
| HOTEL | Hotel Receptionist |
| OFFICER | Court Officer |
| SLOANE | Unknown Man (Victor Sloane) |
| VOICE2 | Second Voice |

## Folder layout
```
CH01_voice_clips/
├── narrator/
├── elias_vale/
├── arthur_bell/
├── samuel_whitmore/
├── detective_mercer/
├── thomas_reed/
├── judge_whitaker/
├── walter_finch/
├── hotel_receptionist/
├── court_officer/
├── unknown_man/
├── second_voice/
├── file_list.txt
└── README.md
```

## Notes
- Clips are mono 24 kHz MP3 @ 128 kbps (matching source).
- Timestamps were taken from the provided audio transcript; some edges may need fine-tuning (a few hundred ms) for perfect silence padding or to remove residual breath/SFX.
- Player-choice / interactive branches are not present in this single continuous recording; only the linear take was split.
- Total: 145 clips.

## Suggested next steps
1. Listen to a few clips and adjust start/end times if any cut is early/late.
2. Add a short silence pad (50–100 ms) at the end of each clip if needed for game engine playback.
3. For interactive dialogue, record alternate takes later and use the same ID + suffix (A/B/C).
